String cleanEmail(String raw) => raw.trim().toLowerCase();

String? emailError(String raw) {
  final value = cleanEmail(raw);
  if (value.isEmpty) return 'Escribe el correo.';
  // Validación práctica (no RFC completo).
  final ok = RegExp(
    r'^[a-z0-9.!#$%&*+/=?^_`{|}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
  ).hasMatch(value);
  if (!ok) return 'El correo no es válido.';
  return null;
}
