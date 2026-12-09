import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/attendee.dart';
import '../domain/phone.dart';
import 'attendee_page.dart';
import 'cci_nav.dart';
import 'scope.dart';
import 'widgets.dart';

enum _PeopleFilter {
  registered,
  checkedIn,
  notCheckedIn,
  inside,
  outside,
  emailPending,
  emailSent,
}

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key});

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  final _search = TextEditingController();
  var _filter = _PeopleFilter.registered;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = AttendeesScope.of(context);
    final event = store.selectedEvent;
    final days = event?.days ?? 1;
    final day = event?.suggestedDay() ?? 1;
    final presenceOn = event?.presenceToggleEnabled ?? false;
    final filter =
        (!presenceOn &&
            (_filter == _PeopleFilter.inside ||
                _filter == _PeopleFilter.outside))
        ? _PeopleFilter.registered
        : _filter;
    final query = _search.text.trim().toLowerCase();
    final people = store.attendees.where((attendee) {
      final matchesQuery =
          query.isEmpty ||
          attendee.name.toLowerCase().contains(query) ||
          attendee.email.toLowerCase().contains(query) ||
          attendee.phone.contains(query);
      return matchesQuery && _matchesFilter(attendee, day: day, filter: filter);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Personas',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
              ),
              if (event != null)
                Text(
                  event.name,
                  style: const TextStyle(color: CciColors.muted),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${store.total} · ${store.checkedInCount} ingresaron · '
                  '${store.pendingCount} sin ingreso'
                  '${presenceOn ? ' · ${store.insideCountForDay(day)} dentro · ${store.outsideCountForDay(day)} fuera' : ''}\n'
                  '${store.emailSentCount} enviados · '
                  '${store.emailPendingCount} por enviar'
                  '${store.cashCount > 0 ? ' (${store.cashCount} efectivo)' : ''}',
                  style: TextStyle(
                    color: store.cashCount > 0
                        ? CciColors.warn
                        : CciColors.muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Buscar por nombre, correo o celular',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: [
              _chip('Todos', _PeopleFilter.registered),
              _chip('Ingresaron', _PeopleFilter.checkedIn),
              _chip('Sin ingreso', _PeopleFilter.notCheckedIn),
              if (presenceOn) ...[
                _chip('Dentro', _PeopleFilter.inside),
                _chip('Fuera', _PeopleFilter.outside),
              ],
              _chip('Por enviar', _PeopleFilter.emailPending),
              _chip('Enviados', _PeopleFilter.emailSent),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: people.isEmpty
              ? const Center(
                  child: Text(
                    'No hay personas con ese filtro.',
                    style: TextStyle(color: CciColors.muted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                  itemCount: people.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: CciColors.line),
                  itemBuilder: (context, index) {
                    final attendee = people[index];
                    final extras = <String>[
                      if (attendee.needsRefreshment) 'Refrigerio',
                      if (attendee.boughtShirt)
                        attendee.shirtSize.isEmpty
                            ? 'Camisa'
                            : 'Camisa ${attendee.shirtSize}',
                      if (attendee.paysInCash) 'Efectivo',
                      if (!attendee.paysInCash &&
                          attendee.paymentMethod.trim().isNotEmpty)
                        attendee.paymentLabel,
                      if (attendee.ministry.trim().isNotEmpty)
                        attendee.ministry.trim(),
                    ];
                    return ListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      title: Text(attendee.name),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 2, right: 4),
                        child: Text(
                          [
                            if (attendee.email.isNotEmpty) attendee.email,
                            formatPhone(attendee.phone),
                            attendee.daysSummary(days),
                            if (extras.isNotEmpty) extras.join(' · '),
                          ].join('\n'),
                        ),
                      ),
                      isThreeLine: true,
                      trailing: _trailingChip(
                        attendee,
                        day: day,
                        presenceOn: presenceOn,
                      ),
                      onTap: () =>
                          cciPush<void>(context, AttendeePage(id: attendee.id)),
                      onLongPress: () => _confirmDelete(attendee),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _trailingChip(
    Attendee attendee, {
    required int day,
    required bool presenceOn,
  }) {
    final emailChip = EmailStatusChip(
      sent: attendee.showsPassAsSent,
      compact: true,
    );
    final filter =
        (!presenceOn &&
            (_filter == _PeopleFilter.inside ||
                _filter == _PeopleFilter.outside))
        ? _PeopleFilter.registered
        : _filter;
    return switch (filter) {
      _PeopleFilter.registered ||
      _PeopleFilter.checkedIn ||
      _PeopleFilter.notCheckedIn ||
      _PeopleFilter.inside ||
      _PeopleFilter.outside => SizedBox(
        width: 92,
        child: Align(
          alignment: Alignment.centerRight,
          child: Wrap(
            direction: Axis.vertical,
            spacing: 2,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: [
              emailChip,
              if (presenceOn && attendee.checkedInOnDay(day))
                _PresenceChip(inside: attendee.isInsideOnDay(day))
              else
                StatusChip(checkedIn: attendee.checkedIn, compact: true),
            ],
          ),
        ),
      ),
      _PeopleFilter.emailPending || _PeopleFilter.emailSent => emailChip,
    };
  }

  Future<void> _confirmDelete(Attendee attendee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CciColors.card,
        title: const Text('¿Eliminar pase?'),
        content: Text('Se borrará el registro de ${attendee.name}.'),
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
    final ok = await AttendeesScope.of(context).deleteAttendee(attendee.id);
    if (!mounted) return;
    showCciMessage(
      context,
      ok ? 'Pase eliminado.' : 'No se pudo eliminar el pase.',
    );
  }

  bool _matchesFilter(
    Attendee attendee, {
    required int day,
    required _PeopleFilter filter,
  }) {
    return switch (filter) {
      _PeopleFilter.registered => true,
      _PeopleFilter.checkedIn => attendee.checkedIn,
      _PeopleFilter.notCheckedIn => !attendee.checkedIn,
      _PeopleFilter.inside =>
        attendee.checkedInOnDay(day) && attendee.isInsideOnDay(day),
      _PeopleFilter.outside =>
        attendee.checkedInOnDay(day) && !attendee.isInsideOnDay(day),
      _PeopleFilter.emailPending => attendee.needsPassDelivery,
      _PeopleFilter.emailSent => attendee.showsPassAsSent,
    };
  }

  Widget _chip(String label, _PeopleFilter filter) {
    final presenceOn =
        AttendeesScope.of(context).selectedEvent?.presenceToggleEnabled ??
        false;
    final effective =
        (!presenceOn &&
            (_filter == _PeopleFilter.inside ||
                _filter == _PeopleFilter.outside))
        ? _PeopleFilter.registered
        : _filter;
    final selected = effective == filter;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: CciColors.orange,
        backgroundColor: CciColors.card,
        labelStyle: TextStyle(
          color: CciColors.white,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        side: const BorderSide(color: CciColors.line),
        onSelected: (_) => setState(() => _filter = filter),
      ),
    );
  }
}

class _PresenceChip extends StatelessWidget {
  const _PresenceChip({required this.inside});

  final bool inside;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: (inside ? CciColors.ok : CciColors.warn).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        inside ? 'Dentro' : 'Fuera',
        style: TextStyle(
          color: inside ? CciColors.ok : CciColors.warn,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
