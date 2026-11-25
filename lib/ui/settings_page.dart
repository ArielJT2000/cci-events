import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../data/attendee_store.dart';
import '../services/auth_service.dart';
import 'scope.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _staff = TextEditingController();
  AttendeeStore? _store;
  var _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _store = AttendeesScope.of(context);
    if (!_ready) {
      _staff.text = _store!.staffName;
      _ready = true;
    }
  }

  @override
  void dispose() {
    final store = _store;
    if (store != null) {
      unawaited(store.setStaffName(_staff.text, notify: false));
    }
    _staff.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Text(
            'Nombre de quien escanea',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _staff,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(hintText: 'Acceso'),
          ),
          const SizedBox(height: 8),
          const Text(
            'Ese nombre queda guardado cuando un pase entra por la puerta.',
            style: TextStyle(color: CciColors.muted),
          ),
          const SizedBox(height: 16),
          CciButton(
            label: 'Guardar',
            onPressed: () async {
              await _store?.setStaffName(_staff.text);
              if (!context.mounted) return;
              showCciMessage(context, 'Listo.');
            },
          ),
          const SizedBox(height: 28),
          const Text(
            'Dónde viven los datos',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Las inscripciones y el control de ingreso se sincronizan en la nube. Este teléfono y otras puertas ven la misma lista en tiempo real. También queda una copia local por si no hay red.',
            style: TextStyle(color: CciColors.muted, height: 1.4),
          ),
          const SizedBox(height: 8),
          const Text(
            'El pase se envía por correo con PDF, Google Wallet y, si hay certificados, Apple Wallet (.pkpass).',
            style: TextStyle(color: CciColors.muted, height: 1.4),
          ),
          const SizedBox(height: 28),
          const Text(
            'Datos de ensayo',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Borra todas las personas del evento activo (local y nube). '
            'El evento se mantiene.',
            style: TextStyle(color: CciColors.muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          CciButton(
            label: 'Borrar personas del evento',
            primary: false,
            onPressed: () async {
              final store = _store;
              if (store == null || store.selectedEvent == null) {
                showCciMessage(context, 'Selecciona un evento primero.');
                return;
              }
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  backgroundColor: CciColors.card,
                  title: const Text('¿Borrar personas?'),
                  content: Text(
                    'Se eliminarán ${store.total} registros de '
                    '“${store.selectedEvent!.name}”.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text(
                        'Borrar',
                        style: TextStyle(color: CciColors.bad),
                      ),
                    ),
                  ],
                ),
              );
              if (confirmed != true || !context.mounted) return;
              final removed = await store.clearSelectedEventAttendees();
              if (!context.mounted) return;
              showCciMessage(
                context,
                removed > 0
                    ? 'Se borraron $removed personas.'
                    : 'No había personas que borrar.',
              );
            },
          ),
          const SizedBox(height: 28),
          const Text('Sesión', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
            FirebaseAuth.instance.currentUser?.email ?? 'Personal CCI',
            style: const TextStyle(color: CciColors.muted),
          ),
          const SizedBox(height: 12),
          CciButton(
            label: 'Cerrar sesión',
            primary: false,
            onPressed: () async {
              await _store?.setStaffName(_staff.text, notify: false);
              await AuthService().signOut();
            },
          ),
        ],
      ),
    );
  }
}
