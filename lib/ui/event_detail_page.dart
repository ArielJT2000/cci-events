import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/cci_event.dart';
import 'cci_nav.dart';
import 'import_page.dart';
import 'register_page.dart';
import 'scope.dart';
import 'widgets.dart';

/// Totales e ingresos por evento (fuera del home).
class EventDetailPage extends StatelessWidget {
  const EventDetailPage({
    super.key,
    required this.eventId,
    required this.onOpenPeople,
    required this.onOpenScan,
  });

  final String eventId;
  final VoidCallback onOpenPeople;
  final VoidCallback onOpenScan;

  Future<void> _togglePresence(BuildContext context, CciEvent event) async {
    final store = AttendeesScope.of(context);
    final next = event.copyWith(
      presenceToggleEnabled: !event.presenceToggleEnabled,
      clearGroupOutingEndsAt: event.presenceToggleEnabled,
    );
    final error = await store.updateEvent(next);
    if (!context.mounted) return;
    if (error != null) showCciMessage(context, error);
  }

  Future<void> _startGroupOuting(BuildContext context, CciEvent event) async {
    final store = AttendeesScope.of(context);
    final day = event.suggestedDay();
    final hours = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CciColors.card,
        title: const Text('Salida grupal'),
        content: const Text(
          'Marca fuera a todos los que están dentro. '
          'Elige cuánto tiempo tienen para regresar sin aprobación extra.',
          style: TextStyle(height: 1.35),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 1),
            child: const Text('1 h'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 2),
            child: const Text('2 h'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 3),
            child: const Text('3 h'),
          ),
        ],
      ),
    );
    if (hours == null || !context.mounted) return;
    final count = await store.startGroupOuting(
      day: day,
      returnWindow: Duration(hours: hours),
    );
    if (!context.mounted) return;
    showCciMessage(
      context,
      count == 0
          ? 'Nadie estaba dentro. Ventana de regreso abierta $hours h.'
          : 'Salieron $count · ventana de regreso $hours h.',
    );
  }

  Future<void> _endGroupOuting(BuildContext context) async {
    await AttendeesScope.of(context).endGroupOuting();
    if (!context.mounted) return;
    showCciMessage(context, 'Ventana de salida grupal cerrada.');
  }

  @override
  Widget build(BuildContext context) {
    final store = AttendeesScope.of(context);
    CciEvent? event;
    for (final item in store.events) {
      if (item.id == eventId) {
        event = item;
        break;
      }
    }
    if (event == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Evento')),
        body: const Center(
          child: Text(
            'Este evento ya no existe.',
            style: TextStyle(color: CciColors.muted),
          ),
        ),
      );
    }

    final selected = event;
    final days = selected.days;
    final cash = store.cashCount;
    final day = selected.suggestedDay();
    final presenceOn = selected.presenceToggleEnabled;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(selected.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            days == 1
                ? 'Evento de 1 día · ${store.total} registradas'
                : 'Evento de $days días · ${store.total} registradas',
            style: const TextStyle(color: CciColors.muted, height: 1.35),
          ),
          if (selected.startsAt != null) ...[
            const SizedBox(height: 6),
            Text(
              'Inicio: ${selected.startsAt!.day}/${selected.startsAt!.month}/${selected.startsAt!.year}',
              style: const TextStyle(color: CciColors.muted),
            ),
          ],
          const SizedBox(height: 22),
          Text(
            'Ingreso',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.65,
            children: [
              StatCard(
                label: 'Ingresaron',
                value: '${store.checkedInCount}',
                color: CciColors.ok,
              ),
              StatCard(
                label: 'Sin ingreso',
                value: '${store.pendingCount}',
                color: CciColors.warn,
              ),
            ],
          ),
          if (presenceOn) ...[
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.65,
              children: [
                StatCard(
                  label: 'Dentro',
                  value: '${store.insideCountForDay(day)}',
                  color: CciColors.ok,
                ),
                StatCard(
                  label: 'Fuera',
                  value: '${store.outsideCountForDay(day)}',
                  color: CciColors.warn,
                ),
              ],
            ),
          ],
          if (days > 1) ...[
            const SizedBox(height: 16),
            for (var d = 1; d <= days; d++) ...[
              _DayStatRow(
                day: d,
                entered: store.checkedInCountForDay(d),
                pending: store.pendingCountForDay(d),
                suggested: selected.suggestedDay() == d,
              ),
              if (d < days) const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 22),
          Text(
            'Presencia',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Control de salida/reingreso'),
            subtitle: Text(
              presenceOn
                  ? 'El QR alterna dentro ↔ fuera tras el primer ingreso del día.'
                  : 'Un ingreso por día; re-escaneo = ya usado.',
              style: const TextStyle(color: CciColors.muted, fontSize: 13),
            ),
            value: presenceOn,
            activeThumbColor: CciColors.orange,
            onChanged: (_) => _togglePresence(context, selected),
          ),
          if (presenceOn) ...[
            const SizedBox(height: 8),
            if (selected.hasActiveGroupOuting) ...[
              Text(
                'Salida grupal activa hasta '
                '${selected.groupOutingEndsAt!.toLocal().hour.toString().padLeft(2, '0')}:'
                '${selected.groupOutingEndsAt!.toLocal().minute.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: CciColors.ok,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 10),
              CciButton(
                label: 'Cerrar ventana de regreso',
                icon: Icons.timer_off_outlined,
                primary: false,
                onPressed: () => _endGroupOuting(context),
              ),
            ] else ...[
              const Text(
                'Traslado: marca fuera a todos los que están dentro '
                'y abre una ventana de regreso.',
                style: TextStyle(color: CciColors.muted, fontSize: 13, height: 1.35),
              ),
              const SizedBox(height: 10),
              CciButton(
                label: 'Iniciar salida grupal',
                icon: Icons.directions_walk,
                primary: false,
                onPressed: () => _startGroupOuting(context, selected),
              ),
            ],
          ],
          const SizedBox(height: 22),
          Text(
            'Pases / correo',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            cash > 0
                ? 'Efectivo ($cash) siempre aparece en Por enviar.'
                : 'Enviados = correo automático listo.',
            style: const TextStyle(color: CciColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.65,
            children: [
              StatCard(
                label: 'Enviados',
                value: '${store.emailSentCount}',
                color: CciColors.ok,
              ),
              StatCard(
                label: 'Por enviar',
                value: '${store.emailPendingCount}',
                color: CciColors.warn,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            'Acciones',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          CciButton(
            label: 'Importar lista',
            icon: Icons.upload_file,
            onPressed: () => cciPush<void>(context, const ImportPage()),
          ),
          const SizedBox(height: 10),
          CciButton(
            label: 'Personas',
            icon: Icons.people_outline,
            onPressed: () {
              Navigator.of(context).pop();
              onOpenPeople();
            },
          ),
          const SizedBox(height: 10),
          CciButton(
            label: 'Escanear ingreso',
            icon: Icons.qr_code_scanner,
            onPressed: () {
              Navigator.of(context).pop();
              onOpenScan();
            },
          ),
          const SizedBox(height: 10),
          CciButton(
            label: 'Registrar una persona',
            icon: Icons.person_add_alt_1,
            primary: false,
            onPressed: () => cciPush<void>(context, const RegisterPage()),
          ),
        ],
      ),
    );
  }
}

class _DayStatRow extends StatelessWidget {
  const _DayStatRow({
    required this.day,
    required this.entered,
    required this.pending,
    required this.suggested,
  });

  final int day;
  final int entered;
  final int pending;
  final bool suggested;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: CciColors.card.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: suggested ? CciColors.orange : CciColors.line,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Día $day${suggested ? ' · hoy' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  '$entered ingresaron · $pending sin ingreso',
                  style: const TextStyle(color: CciColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
          Text(
            '$entered',
            style: const TextStyle(
              color: CciColors.ok,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
