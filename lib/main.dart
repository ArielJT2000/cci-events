import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app/cci_app.dart';
import 'data/attendee_store.dart';
import 'firebase_options.dart';
import 'services/auth_service.dart';
import 'ui/scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Solo personal con email/contraseña; cierra anónimos u otras sesiones.
  await AuthService().enforceStaffSession();
  // Scope base (vacío): evita crash si alguna pantalla se reconstruye
  // fuera de la sesión con Firestore. La sesión real anida otro scope.
  runApp(AttendeesScope(store: AttendeeStore.memory(), child: const CciApp()));
}
