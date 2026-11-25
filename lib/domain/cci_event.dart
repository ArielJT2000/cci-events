class CciEvent {
  const CciEvent({
    required this.id,
    required this.name,
    required this.createdAt,
    this.startsAt,
    this.durationDays = 1,
    this.active = true,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime? startsAt;

  /// Cuántos días dura el evento (1 = un solo ingreso; 3 = Cumbre, etc.).
  final int durationDays;
  final bool active;

  int get days => durationDays.clamp(1, 30);

  /// En eventos de varios días el check-in abre a las 6:00 a.m. (hora local).
  static const int multiDayCheckInOpenHour = 6;

  bool get isMultiDay => days > 1;

  /// Eventos de 1 día: siempre abierto. Multi-día: desde las 6:00 a.m. local.
  bool isCheckInOpen({DateTime? now}) {
    if (!isMultiDay) return true;
    final local = (now ?? DateTime.now()).toLocal();
    return local.hour >= multiDayCheckInOpenHour;
  }

  /// Hora local a la que vuelve a abrirse (solo multi-día, si está cerrado).
  DateTime? nextCheckInOpenAt({DateTime? now}) {
    if (!isMultiDay) return null;
    final local = (now ?? DateTime.now()).toLocal();
    if (local.hour >= multiDayCheckInOpenHour) return null;
    return DateTime(
      local.year,
      local.month,
      local.day,
      multiDayCheckInOpenHour,
    );
  }

  /// Día del evento según la fecha de hoy y [startsAt] (1-based).
  /// En multi-día, el cambio de día es a las 6:00 a.m. local (no a medianoche).
  int suggestedDay({DateTime? now}) {
    final start = startsAt;
    if (start == null) return 1;
    final localNow = (now ?? DateTime.now()).toLocal();
    final effective = isMultiDay && localNow.hour < multiDayCheckInOpenHour
        ? localNow.subtract(const Duration(days: 1))
        : localNow;
    final startLocal = DateTime(start.year, start.month, start.day);
    final todayLocal = DateTime(effective.year, effective.month, effective.day);
    final diff = todayLocal.difference(startLocal).inDays;
    if (diff < 0) return 1;
    if (diff >= days) return days;
    return diff + 1;
  }

  CciEvent copyWith({
    String? name,
    DateTime? startsAt,
    int? durationDays,
    bool? active,
  }) {
    return CciEvent(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      startsAt: startsAt ?? this.startsAt,
      durationDays: durationDays ?? this.durationDays,
      active: active ?? this.active,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'startsAt': startsAt?.toUtc().toIso8601String(),
      'durationDays': days,
      'active': active,
    };
  }

  Map<String, Object?> toFirestore() {
    return {
      'name': name,
      'createdAt': createdAt.toUtc(),
      'startsAt': startsAt?.toUtc(),
      'durationDays': days,
      'active': active,
    };
  }

  static CciEvent? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, Object?>.from(raw);
    final id = json['id'];
    final name = json['name'];
    final createdAt = json['createdAt'];
    if (id is! String || name is! String || createdAt is! String) return null;
    final created = DateTime.tryParse(createdAt);
    if (created == null) return null;
    final startsRaw = json['startsAt'];
    final active = json['active'];
    return CciEvent(
      id: id,
      name: name,
      createdAt: created,
      startsAt: startsRaw is String ? DateTime.tryParse(startsRaw) : null,
      durationDays: _asDays(json['durationDays']),
      active: active is bool ? active : true,
    );
  }

  static CciEvent? fromFirestore(String id, Map<String, Object?> data) {
    final name = data['name'];
    final createdAt = _asDateTime(data['createdAt']);
    if (name is! String || createdAt == null) return null;
    final active = data['active'];
    return CciEvent(
      id: id,
      name: name,
      createdAt: createdAt,
      startsAt: _asDateTime(data['startsAt']),
      durationDays: _asDays(data['durationDays']),
      active: active is bool ? active : true,
    );
  }

  static int _asDays(Object? value) {
    if (value is int) return value.clamp(1, 30);
    if (value is num) return value.toInt().clamp(1, 30);
    return 1;
  }

  static DateTime? _asDateTime(Object? value) {
    if (value is DateTime) return value.toUtc();
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }
}
