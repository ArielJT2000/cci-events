import 'attendee.dart';

enum CheckInStatus { admitted, alreadyUsed, unknown }

class CheckInResult {
  const CheckInResult({
    required this.status,
    required this.attendees,
    this.attendee,
    this.day = 1,
  });

  final CheckInStatus status;
  final List<Attendee> attendees;
  final Attendee? attendee;
  final int day;
}

String? tokenFromCode(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;

  final uri = Uri.tryParse(value);
  if (uri != null && uri.hasScheme) {
    if (uri.scheme.toLowerCase() == 'cci' && uri.host.toLowerCase() == 'pase') {
      final segment = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
      return _cleanToken(segment.isEmpty ? uri.path : segment);
    }
    final pase = uri.pathSegments.indexWhere(
      (part) => part.toLowerCase() == 'pase',
    );
    if (pase != -1 && pase + 1 < uri.pathSegments.length) {
      return _cleanToken(uri.pathSegments[pase + 1]);
    }
  }

  return _cleanToken(value);
}

String? _cleanToken(String value) {
  final cleaned = value.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (cleaned.length < 8 || cleaned.length > 16) return null;
  return cleaned;
}

CheckInResult applyCheckIn({
  required List<Attendee> attendees,
  required String rawCode,
  required String staffName,
  required DateTime now,
  int day = 1,
}) {
  final token = tokenFromCode(rawCode);
  if (token == null) {
    return CheckInResult(
      status: CheckInStatus.unknown,
      attendees: attendees,
      day: day,
    );
  }

  final index = attendees.indexWhere((attendee) => attendee.token == token);
  if (index == -1) {
    return CheckInResult(
      status: CheckInStatus.unknown,
      attendees: attendees,
      day: day,
    );
  }

  final current = attendees[index];
  if (current.checkedInOnDay(day)) {
    return CheckInResult(
      status: CheckInStatus.alreadyUsed,
      attendees: attendees,
      attendee: current,
      day: day,
    );
  }

  final who = staffName.trim().isEmpty ? 'Acceso' : staffName.trim();
  final updated = current.withDayCheckIn(day: day, at: now, by: who);
  final next = [...attendees];
  next[index] = updated;
  return CheckInResult(
    status: CheckInStatus.admitted,
    attendees: next,
    attendee: updated,
    day: day,
  );
}
