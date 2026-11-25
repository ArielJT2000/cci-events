import 'package:firebase_auth/firebase_auth.dart';

/// Acceso de personal: solo email/contraseña.
/// Las cuentas se crean en Firebase Console (sin registro en la app).
class AuthService {
  AuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  /// Solo cuentas creadas en Console con email/contraseña.
  static bool isStaffUser(User? user) {
    if (user == null || user.isAnonymous) return false;
    return user.providerData.any((p) => p.providerId == 'password');
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  Future<void> signOut() => _auth.signOut();

  /// Cierra anónimos u otras sesiones que no sean personal.
  Future<void> enforceStaffSession() async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (!isStaffUser(user)) {
      await _auth.signOut();
    }
  }

  static String messageFor(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-email':
          return 'El correo no es válido.';
        case 'user-disabled':
          return 'Esta cuenta está deshabilitada.';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Correo o contraseña incorrectos.';
        case 'too-many-requests':
          return 'Demasiados intentos. Espera un momento.';
        case 'network-request-failed':
          return 'Sin conexión. Revisa tu red.';
        case 'operation-not-allowed':
          return 'El inicio de sesión con correo no está activo. Contacta a un administrador.';
        default:
          return 'No se pudo iniciar sesión (${error.code}).';
      }
    }
    return 'No se pudo iniciar sesión.';
  }
}
