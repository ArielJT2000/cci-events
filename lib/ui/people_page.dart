import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../domain/attendee.dart';
import '../domain/phone.dart';
import 'attendee_page.dart';
import 'cci_nav.dart';
import 'scope.dart';
import 'widgets.dart';

enum _PeopleFilter { registered, emailPending, emailSent }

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
    final query = _search.text.trim().toLowerCase();
    final people = store.attendees.where((attendee) {
      final matchesQuery =
          query.isEmpty ||
          attendee.name.toLowerCase().contains(query) ||
          attendee.email.toLowerCase().contains(query) ||
          attendee.phone.contains(query);
      return matchesQuery && _matchesFilter(attendee);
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
              Builder(
                builder: (_) {
                  final all = store.attendees;
                  final cash = all.where((a) => a.paysInCash).length;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${all.length} registradas'
                      '${cash > 0 ? ' · $cash en efectivo' : ''}',
                      style: TextStyle(
                        color: cash > 0 ? CciColors.warn : CciColors.muted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  );
                },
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
              _chip('Registrados', _PeopleFilter.registered),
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
                      title: Text(attendee.name),
                      subtitle: Text(
                        [
                          if (attendee.email.isNotEmpty) attendee.email,
                          formatPhone(attendee.phone),
                          attendee.daysSummary(days),
                          if (extras.isNotEmpty) extras.join(' · '),
                        ].join('\n'),
                      ),
                      isThreeLine: extras.isNotEmpty,
                      trailing: _trailingChip(attendee),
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

  Widget _trailingChip(Attendee attendee) {
    // En Registrados mostramos estado del correo (lo que confunde con "Pendiente").
    return switch (_filter) {
      _PeopleFilter.registered => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          EmailStatusChip(sent: attendee.passEmailSent),
          const SizedBox(height: 4),
          StatusChip(checkedIn: attendee.checkedIn),
        ],
      ),
      _PeopleFilter.emailPending ||
      _PeopleFilter.emailSent => EmailStatusChip(sent: attendee.passEmailSent),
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

  bool _matchesFilter(Attendee attendee) {
    return switch (_filter) {
      _PeopleFilter.registered => true,
      _PeopleFilter.emailPending =>
        attendee.email.isNotEmpty && !attendee.passEmailSent,
      _PeopleFilter.emailSent => attendee.passEmailSent,
    };
  }

  Widget _chip(String label, _PeopleFilter filter) {
    final selected = _filter == filter;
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
