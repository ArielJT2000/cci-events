import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/attendee.dart';
import '../domain/phone.dart';
import '../services/pass_delivery.dart';
import 'cci_qr.dart';
import 'scope.dart';
import 'widgets.dart';

class AttendeePage extends StatefulWidget {
  const AttendeePage({super.key, required this.id, this.autoDeliver = false});

  final String id;
  final bool autoDeliver;

  @override
  State<AttendeePage> createState() => _AttendeePageState();
}

class _AttendeePageState extends State<AttendeePage> {
  var _busy = false;
  var _autoStarted = false;
  String? _deliveryNote;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.autoDeliver || _autoStarted) return;
    final attendee = AttendeesScope.of(context).findById(widget.id);
    if (attendee == null) return;
    _autoStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (attendee.paysInCash) {
        setState(() {
          _deliveryNote =
              'Pago en efectivo: confirma el cobro y envía el pase manualmente.';
        });
        return;
      }
      _sendAutomatically(attendee);
    });
  }

  Future<void> _sendAutomatically(Attendee attendee) async {
    final event = AttendeesScope.of(context).selectedEvent;
    setState(() {
      _busy = true;
      _deliveryNote = 'Enviando pase a ${attendee.email}...';
    });
    final result = await deliverPassSilently(attendee, event: event);
    if (!mounted) return;
    setState(() => _busy = false);

    switch (result.status) {
      case PassDeliveryStatus.sent:
        await AttendeesScope.of(context).markPassEmailSent(attendee.id);
        if (!mounted) return;
        setState(() => _deliveryNote = 'Pase enviado a ${attendee.email}.');
        showCciMessage(context, 'Pase enviado por correo.');
      case PassDeliveryStatus.notConfigured:
        setState(() {
          _deliveryNote =
              'El pase se creó. Para enviar correo automático configura Resend (ver firebase/EMAIL_WALLET.md).';
        });
      case PassDeliveryStatus.failed:
        setState(() {
          _deliveryNote =
              result.message ?? 'No se pudo enviar el pase por correo.';
        });
    }
  }

  Future<void> _share(Attendee attendee) async {
    setState(() => _busy = true);
    try {
      await sharePassPdf(attendee, origin: shareOrigin(context));
    } catch (_) {
      if (mounted) showCciMessage(context, 'No se pudo compartir el pase.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendEmail(Attendee attendee) async {
    final event = AttendeesScope.of(context).selectedEvent;
    setState(() {
      _busy = true;
      _deliveryNote = 'Enviando pase a ${attendee.email}...';
    });
    final result = await deliverPassSilently(attendee, event: event);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result.status) {
      case PassDeliveryStatus.sent:
        await AttendeesScope.of(context).markPassEmailSent(attendee.id);
        if (!mounted) return;
        setState(() => _deliveryNote = 'Pase enviado a ${attendee.email}.');
        showCciMessage(context, 'Pase enviado por correo.');
      case PassDeliveryStatus.notConfigured:
      case PassDeliveryStatus.failed:
        setState(() {
          _deliveryNote =
              result.message ?? 'No se pudo enviar el pase por correo.';
        });
        showCciMessage(context, _deliveryNote!);
    }
  }

  Future<void> _delete(Attendee attendee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CciColors.card,
        title: const Text('¿Eliminar este pase?'),
        content: Text(
          'Se borrará el registro de ${attendee.name}. No se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(color: CciColors.bad),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    final ok = await AttendeesScope.of(context).deleteAttendee(attendee.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      showCciMessage(context, 'No se pudo eliminar el pase.');
      return;
    }
    showCciMessage(context, 'Pase eliminado.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final attendee = AttendeesScope.of(context).findById(widget.id);
    if (attendee == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(),
        body: const Center(child: Text('Este registro ya no está.')),
      );
    }

    final store = AttendeesScope.of(context);
    final days = store.selectedEvent?.days ?? 1;
    final eventName = store.eventNameFor(attendee.eventId);
    final entered = attendee.checkedInAt;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Pase'),
        actions: [
          IconButton(
            tooltip: 'Compartir',
            onPressed: _busy ? null : () => _share(attendee),
            icon: const Icon(CupertinoIcons.share),
          ),
          IconButton(
            tooltip: 'Eliminar pase',
            onPressed: _busy ? null : () => _delete(attendee),
            icon: const Icon(Icons.delete_outline, color: CciColors.bad),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Row(
            children: [
              StatusChip(checkedIn: attendee.checkedIn),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  entered == null
                      ? 'Pendiente de ingreso'
                      : days > 1
                      ? attendee.daysSummary(days)
                      : 'Ingresó el ${formatWhen(entered)} · ${attendee.checkedInBy ?? 'Acceso'}',
                  style: const TextStyle(color: CciColors.muted),
                ),
              ),
            ],
          ),
          if (_busy || _deliveryNote != null) ...[
            const SizedBox(height: 14),
            if (_busy)
              const LinearProgressIndicator(
                color: CciColors.orange,
                backgroundColor: CciColors.line,
              ),
            if (_deliveryNote != null) ...[
              if (_busy) const SizedBox(height: 10),
              Text(
                _deliveryNote!,
                style: TextStyle(
                  color: _deliveryNote!.contains('enviado')
                      ? CciColors.ok
                      : CciColors.warn,
                  height: 1.35,
                ),
              ),
            ],
          ],
          const SizedBox(height: 18),
          Text(
            attendee.name,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
          ),
          if (eventName != null) ...[
            const SizedBox(height: 4),
            Text(
              eventName,
              style: const TextStyle(
                color: CciColors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            formatPhone(attendee.phone),
            style: const TextStyle(color: CciColors.muted),
          ),
          if (attendee.email.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              attendee.email,
              style: const TextStyle(color: CciColors.muted),
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              EmailStatusChip(sent: attendee.passEmailSent),
              StatusChip(checkedIn: attendee.checkedIn),
              _ExtraChip(label: 'Refrigerio: ${attendee.refreshmentLabel}'),
              _ExtraChip(label: 'Camisa: ${attendee.shirtLabel}'),
              if (attendee.paymentMethod.trim().isNotEmpty)
                _ExtraChip(
                  label: attendee.paysInCash
                      ? 'Pago: Efectivo (manual)'
                      : 'Pago: ${attendee.paymentLabel}',
                ),
              if (attendee.ministry.trim().isNotEmpty)
                _ExtraChip(label: attendee.ministry.trim()),
            ],
          ),
          if (attendee.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              attendee.notes.trim(),
              style: const TextStyle(color: CciColors.muted, height: 1.35),
            ),
          ],
          const SizedBox(height: 22),
          Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: CciColors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: CciQrCode(data: attendee.qrPayload, size: 220),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Código manual',
            textAlign: TextAlign.center,
            style: TextStyle(color: CciColors.muted),
          ),
          const SizedBox(height: 4),
          SelectableText(
            attendee.tokenLabel,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
          if (attendee.email.isNotEmpty) ...[
            const SizedBox(height: 22),
            CciButton(
              label: _busy
                  ? 'Enviando...'
                  : (attendee.passEmailSent
                        ? 'Reenviar por correo'
                        : 'Enviar por correo'),
              icon: Icons.mark_email_read_outlined,
              primary: false,
              onPressed: _busy ? null : () => _sendEmail(attendee),
            ),
            if (!attendee.passEmailSent) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy
                    ? null
                    : () async {
                        await AttendeesScope.of(
                          context,
                        ).markPassEmailSent(attendee.id);
                        if (!context.mounted) return;
                        showCciMessage(
                          context,
                          'Marcado como enviado (sin reenviar).',
                        );
                      },
                child: const Text(
                  'Ya se envió antes — marcar como enviado',
                  style: TextStyle(color: CciColors.muted),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _ExtraChip extends StatelessWidget {
  const _ExtraChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: CciColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: CciColors.line),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }
}
