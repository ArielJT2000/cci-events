import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../data/attendee_store.dart';
import '../services/auth_service.dart';
import 'login_page.dart';
import 'scope.dart';
import 'shell.dart';

/// Tras el splash: login o sesión de personal con store en la nube.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = AuthService();
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      initialData: auth.currentUser,
      builder: (context, snapshot) {
        final staff = AuthService.isStaffUser(snapshot.data);
        return KeyedSubtree(
          key: ValueKey(staff ? 'staff' : 'login'),
          child: staff ? const _StaffSession() : const LoginPage(),
        );
      },
    );
  }
}

class _StaffSession extends StatefulWidget {
  const _StaffSession();

  @override
  State<_StaffSession> createState() => _StaffSessionState();
}

class _StaffSessionState extends State<_StaffSession> {
  AttendeeStore? _store;
  Object? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    try {
      final store = await AttendeeStore.open();
      if (!mounted) {
        store.dispose();
        return;
      }
      setState(() {
        _store = store;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    final store = _store;
    _store = null;
    super.dispose();
    store?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(child: CircularProgressIndicator(color: CciColors.orange)),
      );
    }
    if (_error != null || _store == null) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'No se pudo cargar la sesión.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  '$_error',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: CciColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () async {
                    await AuthService().signOut();
                  },
                  child: const Text('Volver al login'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Navigator anidado: push de Pase/Importar quedan DENTRO del AttendeesScope
    // (si usan el Navigator raíz de MaterialApp, el scope vacío de main gana).
    return AttendeesScope(
      store: _store!,
      child: Navigator(
        onGenerateRoute: (settings) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const HomeShell(),
          );
        },
      ),
    );
  }
}
