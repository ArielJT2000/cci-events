import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../data/attendee_store.dart';
import '../domain/attendee.dart';
import '../domain/csv_import.dart';
import '../services/pass_delivery.dart';
import 'scope.dart';
import 'widgets.dart';

class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  ParsedCsv? _parsed;
  String? _fileName;
  var _busy = false;
  var _sendEmails = true;
  String? _progress;
  ImportSummary? _summary;
  var _emailsSent = 0;
  var _emailsFailed = 0;
  var _emailsSkippedCash = 0;

  Future<void> _pick() async {
    // FileType.any: en macOS/web el filtro "custom" a veces grisea .xlsx.
    final file = await FilePicker.pickFile(
      dialogTitle: 'Lista CSV o Excel',
      type: FileType.any,
    );
    if (file == null) return;
    final name = file.name.toLowerCase();
    final isExcel = name.endsWith('.xlsx') || name.endsWith('.xls');
    final isCsv =
        name.endsWith('.csv') || name.endsWith('.txt') || name.endsWith('.tsv');
    if (!isExcel && !isCsv) {
      if (!mounted) return;
      showCciMessage(context, 'Usa un archivo .csv, .txt o Excel (.xlsx).');
      return;
    }

    final bytes = await file.readAsBytes();
    final ParsedCsv parsed;
    if (isExcel) {
      if (name.endsWith('.xls') && !name.endsWith('.xlsx')) {
        if (!mounted) return;
        showCciMessage(
          context,
          'Guarda el Excel como .xlsx (Excel → Guardar como) e inténtalo de nuevo.',
        );
        return;
      }
      parsed = parseAttendeeExcel(bytes);
    } else {
      parsed = parseAttendeeCsv(utf8.decode(bytes, allowMalformed: true));
    }
    if (!mounted) return;
    setState(() {
      _fileName = file.name;
      _parsed = parsed;
      _summary = null;
      _progress = null;
      _emailsSent = 0;
      _emailsFailed = 0;
      _emailsSkippedCash = 0;
    });
  }

  Future<void> _import() async {
    final parsed = _parsed;
    if (parsed == null || parsed.rows.isEmpty) return;
    final store = AttendeesScope.of(context);
    if (store.selectedEvent == null) {
      showCciMessage(
        context,
        'Selecciona un evento en Inicio antes de importar.',
      );
      return;
    }
    final sendEmails = _sendEmails;
    setState(() {
      _busy = true;
      _progress = 'Importando registros...';
      _emailsSent = 0;
      _emailsFailed = 0;
      _emailsSkippedCash = 0;
    });
    final event = store.selectedEvent;
    final summary = await store.importParsed(parsed);
    if (!mounted) return;

    final cashSkipped = summary.addedAttendees
        .where((attendee) => attendee.paysInCash)
        .length;
    final toEmail = sendEmails
        ? summary.addedAttendees
              .where((attendee) => attendee.shouldAutoEmail)
              .toList()
        : <Attendee>[];

    var sent = 0;
    var failed = 0;
    if (toEmail.isNotEmpty) {
      final total = toEmail.length;
      for (var index = 0; index < total; index++) {
        if (!mounted) return;
        setState(() {
          _progress = 'Enviando correo ${index + 1}/$total (PDF + Resend)...';
        });
        final attendee = toEmail[index];
        final result = await deliverPassSilently(
          attendee,
          event: event,
          uploadToStorage: false,
        );
        if (result.sent) {
          await store.markPassEmailSent(attendee.id);
          sent++;
        } else {
          failed++;
        }
      }
    } else if (!sendEmails) {
      setState(() => _progress = 'Importación lista (sin correos).');
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      _summary = summary;
      _emailsSent = sent;
      _emailsFailed = failed;
      _emailsSkippedCash = cashSkipped;
      _progress = null;
    });

    final totalNow = store.attendees.length;
    if (summary.added + summary.updated > 0) {
      showCciMessage(
        context,
        'Listo: ${summary.added} nuevas, ${summary.updated} actualizadas. '
        'En Personas hay $totalNow.',
      );
    } else if (summary.errors.isNotEmpty) {
      showCciMessage(context, summary.errors.first);
    } else {
      showCciMessage(context, 'No hubo cambios que aplicar.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parsed;
    final store = AttendeesScope.of(context);
    final preview = parsed == null ? null : _preview(parsed, store);
    final hasEvent = store.selectedEvent != null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Importar lista')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Text(
            'Sube el export diario (CSV o Excel .xlsx). Unicidad por correo '
            '(mismo nombre o celular sí pueden coexistir). Mismo correo = un '
            'solo pase (gana el envío más reciente). Efectivo = sin correo automático.',
            style: TextStyle(color: CciColors.muted, height: 1.35),
          ),
          if (!hasEvent) ...[
            const SizedBox(height: 12),
            const Text(
              'Selecciona un evento en Inicio antes de importar.',
              style: TextStyle(
                color: CciColors.bad,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: BoxDecoration(
              color: CciColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CciColors.line),
            ),
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Name,Correo electrónico,Número telefónico,...,Método de pago\n'
                'Ana López,ana@correo.com,+50494757562,...,Transferencia\n'
                'Luis Pérez,luis@correo.com,+50499887766,...,Efectivo',
                style: TextStyle(
                  fontFamily: 'monospace',
                  height: 1.4,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          CciButton(
            label: 'Elegir CSV o Excel',
            icon: Icons.folder_open,
            onPressed: _busy ? null : _pick,
          ),
          if (_fileName != null) ...[
            const SizedBox(height: 14),
            Text(
              _fileName!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          if (preview != null) ...[
            const SizedBox(height: 12),
            _StatLine(
              label: 'Personas en el archivo (correos únicos)',
              value: '${preview.uniquePeople}',
              emphasize: true,
            ),
            _StatLine(
              label: 'Nuevas (crean pase)',
              value: '${preview.toCreate}',
            ),
            _StatLine(
              label: 'Ya registradas (se actualizan)',
              value: '${preview.toUpdate}',
            ),
            _StatLine(
              label: 'Pago en efectivo (sin correo automático)',
              value: '${preview.cashCount}',
              warn: preview.cashCount > 0,
            ),
            _StatLine(
              label: 'Recibirían correo automático',
              value: '${preview.willAutoEmail}',
              ok: preview.willAutoEmail > 0,
            ),
            if (preview.duplicateRows > 0)
              _StatLine(
                label: 'Filas repetidas (mismo correo, gana el último envío)',
                value: '${preview.duplicateRows}',
                warn: true,
              ),
            if (parsed!.errors.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...parsed.errors.map(
                (error) =>
                    Text(error, style: const TextStyle(color: CciColors.bad)),
              ),
            ],
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enviar correo solo a nuevas'),
              subtitle: const Text(
                'No reenvía a existentes ni a pagos en efectivo.',
                style: TextStyle(color: CciColors.muted, fontSize: 13),
              ),
              value: _sendEmails,
              activeThumbColor: CciColors.orange,
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _sendEmails = value),
            ),
            const SizedBox(height: 8),
            if (_progress != null) ...[
              Text(_progress!, style: const TextStyle(color: CciColors.orange)),
              const SizedBox(height: 8),
              const LinearProgressIndicator(
                color: CciColors.orange,
                backgroundColor: CciColors.line,
              ),
              const SizedBox(height: 12),
            ],
            CciButton(
              label: _busy ? 'Trabajando...' : 'Importar',
              icon: Icons.download_done,
              onPressed:
                  _busy ||
                      !hasEvent ||
                      (preview.toCreate == 0 && preview.toUpdate == 0)
                  ? null
                  : _import,
            ),
          ],
          if (_summary != null) ...[
            const SizedBox(height: 18),
            Text(
              'Nuevas: ${_summary!.added}. Actualizadas: ${_summary!.updated}.'
              '${_summary!.duplicatesSkipped > 0 ? ' Sin cambios: ${_summary!.duplicatesSkipped}.' : ''}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              'Ahora en Personas: ${store.attendees.length}',
              style: const TextStyle(color: CciColors.ok),
            ),
            if (_summary!.errors.isNotEmpty) ...[
              const SizedBox(height: 8),
              ..._summary!.errors.map(
                (error) =>
                    Text(error, style: const TextStyle(color: CciColors.bad)),
              ),
            ],
            if (_sendEmails && _summary!.added > 0) ...[
              const SizedBox(height: 6),
              Text(
                'Correos enviados: $_emailsSent'
                '${_emailsFailed > 0 ? ' · fallidos: $_emailsFailed' : ''}'
                '${_emailsSkippedCash > 0 ? ' · efectivo (manual): $_emailsSkippedCash' : ''}.',
                style: TextStyle(
                  color: _emailsFailed > 0 || _emailsSkippedCash > 0
                      ? CciColors.warn
                      : CciColors.ok,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  _Preview _preview(ParsedCsv parsed, AttendeeStore store) {
    final byEmail = {
      for (final attendee in store.attendees)
        if (attendee.email.isNotEmpty) attendee.email: attendee,
    };
    final latestByEmail = <String, ImportRow>{};
    for (final row in parsed.rows) {
      if (row.email.isEmpty) continue;
      latestByEmail[row.email] = row;
    }
    var toCreate = 0;
    var toUpdate = 0;
    var cashCount = 0;
    var willAutoEmail = 0;
    for (final row in latestByEmail.values) {
      final exists = byEmail.containsKey(row.email);
      if (row.paysInCash) {
        cashCount++;
      } else if (!exists) {
        willAutoEmail++;
      }
      if (exists) {
        toUpdate++;
      } else {
        toCreate++;
      }
    }
    final duplicateRows = parsed.rows.length - latestByEmail.length;
    return _Preview(
      uniquePeople: latestByEmail.length,
      toCreate: toCreate,
      toUpdate: toUpdate,
      cashCount: cashCount,
      willAutoEmail: willAutoEmail,
      duplicateRows: duplicateRows,
    );
  }
}

class _Preview {
  const _Preview({
    required this.uniquePeople,
    required this.toCreate,
    required this.toUpdate,
    required this.cashCount,
    required this.willAutoEmail,
    required this.duplicateRows,
  });

  final int uniquePeople;
  final int toCreate;
  final int toUpdate;
  final int cashCount;
  final int willAutoEmail;
  final int duplicateRows;
}

class _StatLine extends StatelessWidget {
  const _StatLine({
    required this.label,
    required this.value,
    this.emphasize = false,
    this.warn = false,
    this.ok = false,
  });

  final String label;
  final String value;
  final bool emphasize;
  final bool warn;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = warn
        ? CciColors.warn
        : ok
        ? CciColors.ok
        : emphasize
        ? CciColors.white
        : CciColors.muted;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: emphasize ? 18 : 15,
            ),
          ),
        ],
      ),
    );
  }
}
