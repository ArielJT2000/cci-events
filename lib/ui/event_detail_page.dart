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

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(selected.name)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            days == 1
                ? 'Evento de 1 día'
                : 'Evento de $days días · el QR se puede registrar cada día',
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
            'Totales',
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
                label: 'Inscritos',
                value: '${store.total}',
                color: CciColors.white,
              ),
              StatCard(
                label: days == 1 ? 'Ingresaron' : 'Algún día',
                value: '${store.checkedInCount}',
                color: CciColors.ok,
              ),
              StatCard(
                label: 'Pendientes',
                value: '${store.pendingCount}',
                color: CciColors.warn,
              ),
              StatCard(label: 'Días', value: '$days', color: CciColors.orange),
            ],
          ),
          if (days > 1) ...[
            const SizedBox(height: 22),
            Text(
              'Por día',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            for (var day = 1; day <= days; day++) ...[
              _DayStatRow(
                day: day,
                entered: store.checkedInCountForDay(day),
                pending: store.pendingCountForDay(day),
                suggested: selected.suggestedDay() == day,
              ),
              if (day < days) const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 24),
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
            label: 'Registrar persona',
            icon: Icons.person_add_alt_1,
            primary: false,
            onPressed: () => cciPush<void>(context, const RegisterPage()),
          ),
          const SizedBox(height: 10),
          CciButton(
            label: 'Ver personas',
            icon: Icons.people_outline,
            primary: false,
            onPressed: () {
              Navigator.of(context).pop();
              onOpenPeople();
            },
          ),
          const SizedBox(height: 10),
          CciButton(
            label: 'Importar lista',
            icon: Icons.upload_file,
            primary: false,
            onPressed: () => cciPush<void>(context, const ImportPage()),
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
                  '$entered ingresaron · $pending pendientes',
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
