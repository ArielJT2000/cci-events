import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../app/theme.dart';
import '../domain/cci_event.dart';
import '../domain/check_in.dart';
import '../domain/phone.dart';
import 'scope.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  final _manual = TextEditingController();
  var _locked = false;
  int? _dayOverride;

  @override
  void dispose() {
    _manual.dispose();
    _controller.dispose();
    super.dispose();
  }

  int _currentDay() {
    final event = AttendeesScope.of(context).selectedEvent;
    if (event == null) return 1;
    return (_dayOverride ?? event.suggestedDay()).clamp(1, event.days);
  }

  Future<void> _handle(String raw, {bool approveReentry = false}) async {
    final code = raw.trim();
    if (code.isEmpty || _locked) return;

    final event = AttendeesScope.of(context).selectedEvent;
    if (event != null && !event.isCheckInOpen()) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: CciColors.card,
          title: const Text(
            'Check-in aún cerrado',
            style: TextStyle(color: CciColors.warn),
          ),
          content: Text(
            'En eventos de ${event.days} días el ingreso con QR se habilita '
            'a partir de las ${CciEvent.multiDayCheckInOpenHour}:00 a.m.\n\n'
            'Vuelve a intentar después de esa hora.',
            style: const TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Entendido'),
            ),
          ],
        ),
      );
      return;
    }

    _locked = true;
    try {
      await _controller.pause();
    } catch (_) {}
    if (!mounted) return;

    final day = _currentDay();
    var result = await AttendeesScope.of(
      context,
    ).checkIn(code, day: day, approveReentry: approveReentry);
    if (!mounted) return;

    if (result.status == CheckInStatus.needsApproval) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: CciColors.card,
          title: const Text(
            '¿Aprobar reingreso?',
            style: TextStyle(color: CciColors.warn),
          ),
          content: Text(
            result.attendee == null
                ? 'Fuera de la ventana de regreso o sin salida grupal.'
                : '${result.attendee!.name}\n\n'
                      'Fuera de la ventana de regreso o no salió en la salida grupal.',
            style: const TextStyle(height: 1.35),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Aprobar'),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        result = await AttendeesScope.of(
          context,
        ).checkIn(code, day: day, approveReentry: true);
      } else {
        _locked = false;
        if (!mounted) return;
        try {
          await _controller.start();
        } catch (_) {}
        return;
      }
      if (!mounted) return;
    }

    await HapticFeedback.mediumImpact();
    if (!mounted) return;

    final attendee = result.attendee;
    final days = event?.days ?? 1;
    final title = switch (result.status) {
      CheckInStatus.admitted =>
        days > 1 ? 'Ingreso día $day' : 'Ingreso registrado',
      CheckInStatus.exited => 'Salida',
      CheckInStatus.reEntered => 'Reingreso',
      CheckInStatus.alreadyUsed =>
        days > 1 ? 'Ya ingresó el día $day' : 'Este pase ya se usó',
      CheckInStatus.needsApproval => 'Reingreso pendiente',
      CheckInStatus.unknown => 'Código no registrado',
    };
    final color = switch (result.status) {
      CheckInStatus.admitted || CheckInStatus.reEntered => CciColors.ok,
      CheckInStatus.exited => CciColors.orange,
      CheckInStatus.alreadyUsed || CheckInStatus.needsApproval =>
        CciColors.warn,
      CheckInStatus.unknown => CciColors.bad,
    };
    final detail = switch (result.status) {
      CheckInStatus.admitted ||
      CheckInStatus.exited ||
      CheckInStatus.reEntered =>
        attendee == null
            ? 'Listo.'
            : days > 1
            ? '${attendee.name}\n${attendee.daysSummary(days)}'
            : attendee.name,
      CheckInStatus.alreadyUsed =>
        attendee == null
            ? 'Ya había ingresado.'
            : () {
                final entry = attendee.checkInForDay(day);
                if (entry == null) return attendee.name;
                return '${attendee.name}\nEntró el ${formatWhen(entry.at)}\nRegistró: ${entry.by ?? 'Acceso'}';
              }(),
      CheckInStatus.needsApproval =>
        attendee?.name ?? 'Se necesita aprobación de staff.',
      CheckInStatus.unknown => 'Revisa que el QR sea de este evento.',
    };

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CciColors.card,
        title: Text(title, style: TextStyle(color: color)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(detail, style: const TextStyle(height: 1.35)),
            if (attendee != null && result.status != CheckInStatus.unknown) ...[
              const SizedBox(height: 14),
              const Divider(color: CciColors.line),
              const SizedBox(height: 8),
              ...attendee.opsSummaryLines.map(
                (line) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    line,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Escanear otro'),
          ),
        ],
      ),
    );

    _locked = false;
    if (!mounted) return;
    try {
      await _controller.start();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final store = AttendeesScope.of(context);
    final event = store.selectedEvent;
    final days = event?.days ?? 1;
    final day = _currentDay();
    final checkInOpen = event?.isCheckInOpen() ?? true;
    final presenceOn = event?.presenceToggleEnabled ?? false;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              presenceOn ? 'Acceso' : 'Entrada',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        if (event == null)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Selecciona un evento desde Inicio.',
                style: TextStyle(color: CciColors.muted),
              ),
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                event.name,
                style: const TextStyle(color: CciColors.muted),
              ),
            ),
          ),
          if (presenceOn)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  event.hasActiveGroupOuting
                      ? 'Salida/reingreso · ventana grupal activa · '
                            'Dentro ${store.insideCountForDay(day)} · '
                            'Fuera ${store.outsideCountForDay(day)}'
                      : 'Salida/reingreso activo · '
                            'Dentro ${store.insideCountForDay(day)} · '
                            'Fuera ${store.outsideCountForDay(day)}',
                  style: const TextStyle(
                    color: CciColors.ok,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          if (days > 1) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  checkInOpen
                      ? 'Check-in abierto · Día $day (desde las ${CciEvent.multiDayCheckInOpenHour}:00 a.m.)'
                      : 'Check-in cerrado hasta las ${CciEvent.multiDayCheckInOpenHour}:00 a.m.',
                  style: TextStyle(
                    color: checkInOpen ? CciColors.ok : CciColors.warn,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (var d = 1; d <= days; d++)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('Día $d'),
                        selected: day == d,
                        showCheckmark: false,
                        selectedColor: CciColors.orange,
                        backgroundColor: CciColors.card,
                        labelStyle: TextStyle(
                          color: CciColors.white,
                          fontWeight: day == d
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                        side: const BorderSide(color: CciColors.line),
                        onSelected: checkInOpen
                            ? (_) => setState(() => _dayOverride = d)
                            : null,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: !checkInOpen
                  ? ColoredBox(
                      color: CciColors.card,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.schedule,
                                size: 48,
                                color: CciColors.warn,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'QR disponible desde las ${CciEvent.multiDayCheckInOpenHour}:00 a.m.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Solo en eventos de más de un día. '
                                'Antes de esa hora no se registran ingresos.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: CciColors.muted,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : MobileScanner(
                      controller: _controller,
                      onDetect: (capture) {
                        if (capture.barcodes.isEmpty) return;
                        final raw = capture.barcodes.first.rawValue;
                        if (raw == null) return;
                        _handle(raw);
                      },
                      errorBuilder: (context, error) {
                        return const ColoredBox(
                          color: CciColors.card,
                          child: Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'No se pudo abrir la cámara. Escribe el código manual de abajo.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: CciColors.muted),
                              ),
                            ),
                          ),
                        );
                      },
                      overlayBuilder: (context, constraints) {
                        return Center(
                          child: Container(
                            width: 220,
                            height: 220,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: CciColors.orange,
                                width: 3,
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manual,
                  enabled: checkInOpen,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    hintText: checkInOpen
                        ? 'Código manual'
                        : 'Disponible desde las ${CciEvent.multiDayCheckInOpenHour}:00 a.m.',
                  ),
                  onSubmitted: checkInOpen ? _handle : null,
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: CciColors.orange,
                  foregroundColor: CciColors.white,
                  disabledBackgroundColor: CciColors.card,
                  minimumSize: const Size(52, 52),
                ),
                onPressed: checkInOpen ? () => _handle(_manual.text) : null,
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
