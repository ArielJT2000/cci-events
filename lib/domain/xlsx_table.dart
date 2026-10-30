import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Lee la primera hoja de un .xlsx como filas de texto (para importar listas).
List<List<String>> readXlsxTable(Uint8List bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final shared = _sharedStrings(archive);
  final sheetPath = _firstSheetPath(archive) ?? 'xl/worksheets/sheet1.xml';
  final sheetFile = _file(archive, sheetPath);
  if (sheetFile == null) {
    throw FormatException('No encontré una hoja en el Excel.');
  }
  final document = XmlDocument.parse(utf8.decode(sheetFile));
  final rows = <int, Map<int, String>>{};
  var maxCol = 0;
  var maxRow = 0;

  for (final row in document.findAllElements('row')) {
    final rowIndex = int.tryParse(row.getAttribute('r') ?? '') ?? 0;
    if (rowIndex <= 0) continue;
    final cells = <int, String>{};
    for (final cell in row.findElements('c')) {
      final ref = cell.getAttribute('r') ?? '';
      final col = _columnIndex(ref);
      if (col < 0) continue;
      cells[col] = _cellText(cell, shared);
      if (col > maxCol) maxCol = col;
    }
    rows[rowIndex] = cells;
    if (rowIndex > maxRow) maxRow = rowIndex;
  }

  if (rows.isEmpty) return const [];

  final table = <List<String>>[];
  for (var r = 1; r <= maxRow; r++) {
    final cells = rows[r] ?? const {};
    if (cells.isEmpty) continue;
    table.add([for (var c = 1; c <= maxCol; c++) (cells[c] ?? '').trim()]);
  }
  return table;
}

String tableToCsv(List<List<String>> table) {
  return table
      .map((row) {
        return row.map(_csvEscape).join(',');
      })
      .join('\n');
}

String _csvEscape(String value) {
  if (value.contains(',') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r')) {
    return '"${value.replaceAll('"', '""')}"';
  }
  return value;
}

List<String> _sharedStrings(Archive archive) {
  final file = _file(archive, 'xl/sharedStrings.xml');
  if (file == null) return const [];
  final document = XmlDocument.parse(utf8.decode(file));
  final values = <String>[];
  for (final item in document.findAllElements('si')) {
    final parts = item.findAllElements('t').map((node) => node.innerText);
    values.add(parts.join());
  }
  return values;
}

String? _firstSheetPath(Archive archive) {
  final workbook = _file(archive, 'xl/workbook.xml');
  final rels = _file(archive, 'xl/_rels/workbook.xml.rels');
  if (workbook == null || rels == null) return null;

  final book = XmlDocument.parse(utf8.decode(workbook));
  final sheet = book
      .findAllElements('sheet')
      .cast<XmlElement?>()
      .firstWhere((element) => element != null, orElse: () => null);
  final relationshipId = sheet?.getAttribute('r:id');
  if (relationshipId == null) return null;

  final relDoc = XmlDocument.parse(utf8.decode(rels));
  for (final rel in relDoc.findAllElements('Relationship')) {
    if (rel.getAttribute('Id') != relationshipId) continue;
    final target = rel.getAttribute('Target');
    if (target == null || target.isEmpty) return null;
    if (target.startsWith('/')) return target.substring(1);
    if (target.startsWith('xl/')) return target;
    return 'xl/$target';
  }
  return null;
}

ArchiveFile? _archiveFile(Archive archive, String path) {
  for (final file in archive.files) {
    if (file.isFile && file.name == path) return file;
  }
  return null;
}

List<int>? _file(Archive archive, String path) {
  final file = _archiveFile(archive, path);
  if (file == null) return null;
  return file.content as List<int>;
}

int _columnIndex(String cellRef) {
  final letters = RegExp(r'^[A-Z]+').firstMatch(cellRef.toUpperCase());
  if (letters == null) return -1;
  var index = 0;
  for (final code in letters.group(0)!.codeUnits) {
    index = index * 26 + (code - 64);
  }
  return index;
}

String _cellText(XmlElement cell, List<String> shared) {
  final type = cell.getAttribute('t');
  final value = cell.getElement('v')?.innerText ?? '';
  if (type == 's') {
    final index = int.tryParse(value);
    if (index == null || index < 0 || index >= shared.length) return '';
    return shared[index];
  }
  if (type == 'inlineStr') {
    return cell.findAllElements('t').map((node) => node.innerText).join();
  }
  return value;
}
