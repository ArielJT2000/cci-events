import 'dart:typed_data';

import 'attendee.dart';
import 'email.dart';
import 'phone.dart';
import 'registration.dart';
import 'xlsx_table.dart';

class ImportRow {
  const ImportRow({
    required this.line,
    required this.name,
    required this.phone,
    required this.email,
    this.needsRefreshment = false,
    this.boughtShirt = false,
    this.shirtSize = '',
    this.ministry = '',
    this.notes = '',
    this.paymentMethod = '',
    this.submissionId = 0,
  });

  final int line;
  final String name;
  final String phone;
  final String email;
  final bool needsRefreshment;
  final bool boughtShirt;
  final String shirtSize;
  final String ministry;
  final String notes;
  final String paymentMethod;

  /// ID de envío FluentForms (mayor = enviado más tarde).
  final int submissionId;

  bool get paysInCash => isCashPaymentMethod(paymentMethod);
}

class ParsedCsv {
  const ParsedCsv({required this.rows, required this.errors});

  final List<ImportRow> rows;
  final List<String> errors;
}

String foldText(String value) {
  return value
      .trim()
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp(r'[¿?¡!]'), '')
      .replaceAll(RegExp(r'\s+'), ' ');
}

bool parseYesNo(String raw) {
  final folded = foldText(raw);
  if (folded.isEmpty) return false;
  return folded == 'si' ||
      folded == 's' ||
      folded == 'true' ||
      folded == '1' ||
      folded == 'yes' ||
      folded == 'y' ||
      folded == 'x' ||
      folded == 'pago' ||
      folded == 'pagado';
}

bool isCashPaymentMethod(String raw) {
  final folded = foldText(raw);
  return folded.contains('efectivo') || folded == 'cash';
}

/// Limpia celdas de Excel/FluentForms (`'+504...`).
String cleanPhoneCell(String raw) {
  var value = raw.trim();
  if (value.startsWith("'")) value = value.substring(1).trim();
  return value;
}

/// Unicidad solo por correo (mismo celular/nombre sí pueden coexistir).
/// Si el mismo correo se repite, gana el envío más reciente:
/// mayor ID de envío, o la última fila del archivo si no hay ID.
List<ImportRow> collapseImportRowsLastWins(List<ImportRow> rows) {
  final byEmail = <String, ImportRow>{};
  final withoutEmail = <ImportRow>[];
  for (final row in rows) {
    if (row.email.isEmpty) {
      withoutEmail.add(row);
      continue;
    }
    final previous = byEmail[row.email];
    if (previous == null) {
      byEmail[row.email] = row;
      continue;
    }
    final prevId = previous.submissionId;
    final nextId = row.submissionId;
    if (nextId > 0 || prevId > 0) {
      if (nextId >= prevId) byEmail[row.email] = row;
    } else {
      // Sin ID: la última fila del archivo gana (re-import / orden cronológico).
      byEmail[row.email] = row;
    }
  }
  return [...byEmail.values, ...withoutEmail];
}

ParsedCsv parseAttendeeCsv(String source) {
  var text = source;
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final rawLines = text.split(RegExp(r'\r?\n'));
  final lines = <({int number, String text})>[];
  for (var index = 0; index < rawLines.length; index++) {
    final line = rawLines[index].trim();
    if (line.isEmpty) continue;
    lines.add((number: index + 1, text: line));
  }
  if (lines.isEmpty) {
    return const ParsedCsv(rows: [], errors: ['El archivo está vacío.']);
  }

  final delimiter = _delimiter(lines.first.text);
  final table = [for (final line in lines) _splitCsv(line.text, delimiter)];
  return parseAttendeeTable(table, firstDataLineNumber: lines.first.number);
}

ParsedCsv parseAttendeeExcel(Uint8List bytes) {
  try {
    final table = readXlsxTable(bytes);
    if (table.isEmpty) {
      return const ParsedCsv(
        rows: [],
        errors: ['El Excel está vacío o no tiene filas.'],
      );
    }
    return parseAttendeeTable(table, firstDataLineNumber: 1);
  } catch (error) {
    return ParsedCsv(rows: const [], errors: ['No pude leer el Excel: $error']);
  }
}

/// Parsea una tabla (CSV ya separado o hoja Excel).
ParsedCsv parseAttendeeTable(
  List<List<String>> table, {
  int firstDataLineNumber = 1,
}) {
  if (table.isEmpty) {
    return const ParsedCsv(rows: [], errors: ['El archivo está vacío.']);
  }

  final header = table.first.map(foldText).toList();
  final nameIndex = _indexOf(header, _isNameColumn);
  final phoneIndex = _indexOf(header, _isPhoneColumn);
  final emailIndex = _indexOf(header, _isEmailColumn);
  final refreshmentIndex = _indexOf(header, _isRefreshmentColumn);
  final shirtIndex = _indexOf(header, _isShirtColumn);
  final sizeIndex = _indexOf(header, _isSizeColumn);
  final ministryIndex = _indexOf(header, _isMinistryColumn);
  final inscriptionIndex = _indexOf(header, _isInscriptionColumn);
  final celebrationIndex = _indexOf(header, _isCelebrationColumn);
  final notesIndex = _indexOf(header, _isNotesColumn);
  final paymentIndex = _indexOf(header, _isPaymentColumn);
  final submissionIndex = _indexOf(header, _isSubmissionIdColumn);

  final hasHeader = nameIndex != -1 && phoneIndex != -1;
  if (!hasHeader && (nameIndex != -1 || phoneIndex != -1)) {
    return const ParsedCsv(
      rows: [],
      errors: [
        'El archivo necesita columnas de nombre y celular/teléfono '
            '(ej. Name, Número telefónico, Correo electrónico).',
      ],
    );
  }

  final dataRows = hasHeader ? table.skip(1).toList() : table;
  final rows = <ImportRow>[];
  final errors = <String>[];

  for (var i = 0; i < dataRows.length; i++) {
    final columns = dataRows[i];
    final lineNumber = firstDataLineNumber + (hasHeader ? i + 1 : i);
    final name = _cell(columns, hasHeader ? nameIndex : 0);
    final phone = cleanPhoneCell(_cell(columns, hasHeader ? phoneIndex : 1));
    final email = _cell(
      columns,
      hasHeader ? (emailIndex == -1 ? -1 : emailIndex) : 2,
    );
    if (name.isEmpty && phone.isEmpty && email.isEmpty) continue;
    if (!hasHeader && columns.length < 3) {
      errors.add('Línea $lineNumber: faltan columnas (nombre,celular,correo).');
      continue;
    }

    final parsedName = cleanName(name);
    final parsedEmail = cleanEmail(email);
    if (nameError(parsedName) != null) {
      errors.add('Línea $lineNumber: falta el nombre.');
      continue;
    }
    if (phoneError(phone) != null) {
      errors.add('Línea $lineNumber: el celular no es válido ($phone).');
      continue;
    }
    if (emailError(parsedEmail) != null) {
      errors.add('Línea $lineNumber: el correo no es válido.');
      continue;
    }

    final needsRefreshment = hasHeader && refreshmentIndex != -1
        ? parseYesNo(_cell(columns, refreshmentIndex))
        : false;
    final boughtShirt = hasHeader && shirtIndex != -1
        ? parseYesNo(_cell(columns, shirtIndex))
        : false;
    final shirtSize = hasHeader && sizeIndex != -1
        ? _cell(columns, sizeIndex).toUpperCase()
        : '';

    var ministry = hasHeader && ministryIndex != -1
        ? cleanName(_cell(columns, ministryIndex))
        : '';
    if (ministry.isEmpty && hasHeader && inscriptionIndex != -1) {
      ministry = cleanName(_cell(columns, inscriptionIndex));
    }

    final noteParts = <String>[];
    if (hasHeader && celebrationIndex != -1) {
      final celebration = cleanName(_cell(columns, celebrationIndex));
      if (celebration.isNotEmpty) noteParts.add(celebration);
    }
    if (hasHeader && notesIndex != -1) {
      final note = _cell(columns, notesIndex).trim();
      if (note.isNotEmpty) noteParts.add(note);
    }

    final paymentMethod = hasHeader && paymentIndex != -1
        ? cleanName(_cell(columns, paymentIndex))
        : '';
    final submissionId = hasHeader && submissionIndex != -1
        ? int.tryParse(
                _cell(
                  columns,
                  submissionIndex,
                ).replaceAll(RegExp(r'[^\d]'), ''),
              ) ??
              0
        : 0;

    rows.add(
      ImportRow(
        line: lineNumber,
        name: parsedName,
        phone: normalizePhone(phone),
        email: parsedEmail,
        needsRefreshment: needsRefreshment,
        boughtShirt: boughtShirt || shirtSize.isNotEmpty,
        shirtSize: shirtSize,
        ministry: ministry,
        notes: noteParts.join(' · '),
        paymentMethod: paymentMethod,
        submissionId: submissionId,
      ),
    );
  }

  if (rows.isEmpty && errors.isEmpty) {
    errors.add('No encontré personas en el archivo.');
  }
  final collapsed = collapseImportRowsLastWins(rows);
  return ParsedCsv(rows: collapsed, errors: errors);
}

bool extrasChanged(Attendee current, ImportRow row) {
  return current.needsRefreshment != row.needsRefreshment ||
      current.boughtShirt != row.boughtShirt ||
      current.shirtSize.toUpperCase() != row.shirtSize.toUpperCase() ||
      current.ministry != row.ministry ||
      current.notes != row.notes ||
      current.paymentMethod != row.paymentMethod ||
      current.name != row.name;
}

int _indexOf(List<String> header, bool Function(String) match) {
  return header.indexWhere(match);
}

bool _isNameColumn(String column) {
  if (column.contains('usuario') || column.contains('archivo')) return false;
  return column == 'name' ||
      column == 'nombre' ||
      column == 'nombres' ||
      column == 'participante' ||
      column.startsWith('nombre ') ||
      column.contains('nombre completo');
}

bool _isPhoneColumn(String column) {
  return column == 'phone' ||
      column == 'celular' ||
      column == 'whatsapp' ||
      column == 'cel' ||
      column == 'tel' ||
      column.contains('celular') ||
      column.contains('telefono') ||
      column.contains('telefonico') ||
      column.contains('phone') ||
      column.contains('mobile') ||
      (column.contains('numero') &&
          (column.contains('tel') ||
              column.contains('cel') ||
              column.contains('phone') ||
              column.contains('whats')));
}

bool _isEmailColumn(String column) {
  return column == 'email' ||
      column == 'mail' ||
      column.contains('correo') ||
      column.contains('email') ||
      column.contains('e-mail');
}

bool _isRefreshmentColumn(String column) {
  return column.contains('refrigerio') ||
      column.contains('almuerzo') ||
      column.contains('lunch') ||
      column == 'snack';
}

bool _isShirtColumn(String column) {
  return column.contains('pago_camisa') ||
      column.contains('pago camisa') ||
      column == 'camisa' ||
      column.contains('compro camisa') ||
      column.contains('compró camisa');
}

bool _isSizeColumn(String column) {
  return column == 'talla' ||
      column.contains('talla') ||
      column == 'size' ||
      column.contains('shirt size');
}

bool _isMinistryColumn(String column) {
  return column.contains('ministerio') ||
      column == 'area' ||
      column.contains('departamento');
}

bool _isInscriptionColumn(String column) {
  return column.contains('inscripcion') ||
      column == 'rol' ||
      column == 'tipo' ||
      column.contains('tipo de');
}

bool _isCelebrationColumn(String column) {
  return column.contains('celebracion') ||
      column.contains('servicio') ||
      column.contains('horario');
}

bool _isNotesColumn(String column) {
  return column.contains('nota') ||
      column.contains('observ') ||
      column == 'comments' ||
      column.contains('comentario');
}

bool _isPaymentColumn(String column) {
  if (column.contains('camisa') || column.contains('shirt')) return false;
  if (column.contains('comprobante') || column.contains('adj')) return false;
  return (column.contains('metodo') && column.contains('pago')) ||
      (column.contains('forma') && column.contains('pago')) ||
      (column.contains('medio') && column.contains('pago')) ||
      column == 'pago' ||
      column == 'payment' ||
      column.contains('payment method') ||
      column.contains('metodo de pago') ||
      column.contains('forma de pago');
}

bool _isSubmissionIdColumn(String column) {
  return column.contains('id de envio') ||
      column.contains('id envio') ||
      column == 'id de envío' ||
      column == 'submission id' ||
      column == 'entry id' ||
      (column.contains('id') && column.contains('envio'));
}

String _delimiter(String line) {
  final commas = ','.allMatches(line).length;
  final semicolons = ';'.allMatches(line).length;
  return semicolons > commas ? ';' : ',';
}

String _cell(List<String> columns, int index) {
  if (index < 0 || index >= columns.length) return '';
  return columns[index].trim();
}

List<String> _splitCsv(String line, String delimiter) {
  final cells = <String>[];
  final buffer = StringBuffer();
  var quoted = false;
  for (var index = 0; index < line.length; index++) {
    final char = line[index];
    if (char == '"') {
      final escaped =
          quoted && index + 1 < line.length && line[index + 1] == '"';
      if (escaped) {
        buffer.write('"');
        index++;
      } else {
        quoted = !quoted;
      }
    } else if (char == delimiter && !quoted) {
      cells.add(buffer.toString().trim());
      buffer.clear();
    } else {
      buffer.write(char);
    }
  }
  cells.add(buffer.toString().trim());
  return cells;
}
