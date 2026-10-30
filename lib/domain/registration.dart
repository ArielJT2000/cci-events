import 'dart:math';

import 'attendee.dart';
import 'email.dart';
import 'phone.dart';

const _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

String cleanName(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

String? nameError(String raw) {
  if (cleanName(raw).length < 2) return 'Escribe el nombre.';
  return null;
}

String randomCode(Random random, int length) {
  return List.generate(
    length,
    (_) => _alphabet[random.nextInt(_alphabet.length)],
  ).join();
}

class AddResult {
  const AddResult._({required this.attendees, this.attendee, this.duplicate});

  const AddResult.saved(Attendee attendee, List<Attendee> attendees)
    : this._(attendees: attendees, attendee: attendee);

  const AddResult.duplicate(Attendee duplicate, List<Attendee> attendees)
    : this._(attendees: attendees, duplicate: duplicate);

  final List<Attendee> attendees;
  final Attendee? attendee;
  final Attendee? duplicate;

  bool get saved => attendee != null;
}

AddResult addAttendee({
  required List<Attendee> attendees,
  required String eventId,
  required String name,
  required String phone,
  required String email,
  required DateTime now,
  required Random random,
  bool needsRefreshment = false,
  bool boughtShirt = false,
  String shirtSize = '',
  String ministry = '',
  String notes = '',
  String paymentMethod = '',
}) {
  final normalizedName = cleanName(name);
  final normalizedPhone = normalizePhone(phone);
  final normalizedEmail = cleanEmail(email);
  if (nameError(normalizedName) != null ||
      phoneError(phone) != null ||
      emailError(normalizedEmail) != null) {
    throw ArgumentError('El nombre, celular o correo no son válidos.');
  }

  // Unicidad por correo (mismo nombre/celular sí pueden coexistir).
  for (final current in attendees) {
    if (current.eventId != eventId) continue;
    if (current.email.isNotEmpty && current.email == normalizedEmail) {
      return AddResult.duplicate(current, attendees);
    }
  }

  final created = Attendee(
    id: _uniqueCode(
      attendees,
      random,
      12,
      (attendee, code) => attendee.id == code,
    ),
    eventId: eventId,
    name: normalizedName,
    phone: normalizedPhone,
    email: normalizedEmail,
    token: _uniqueCode(
      attendees,
      random,
      10,
      (attendee, code) => attendee.token == code,
    ),
    createdAt: now,
    needsRefreshment: needsRefreshment,
    boughtShirt: boughtShirt,
    shirtSize: shirtSize.trim(),
    ministry: ministry.trim(),
    notes: notes.trim(),
    paymentMethod: paymentMethod.trim(),
  );
  return AddResult.saved(created, [...attendees, created]);
}

String _uniqueCode(
  List<Attendee> attendees,
  Random random,
  int length,
  bool Function(Attendee attendee, String code) taken,
) {
  for (var attempt = 0; attempt < 8; attempt++) {
    final code = randomCode(random, length);
    final exists = attendees.any((attendee) => taken(attendee, code));
    if (!exists) return code;
  }
  throw StateError('No se pudo generar un código único.');
}
