class DayCheckIn {
  const DayCheckIn({
    required this.at,
    this.by,
    this.presence = 'inside',
    this.leftInGroupOuting = false,
  });

  final DateTime at;
  final String? by;

  /// `inside` | `outside` — presencia en el venue ese día.
  final String presence;
  final bool leftInGroupOuting;

  bool get isInside => presence != 'outside';

  DayCheckIn copyWith({
    DateTime? at,
    String? by,
    String? presence,
    bool? leftInGroupOuting,
  }) {
    return DayCheckIn(
      at: at ?? this.at,
      by: by ?? this.by,
      presence: presence ?? this.presence,
      leftInGroupOuting: leftInGroupOuting ?? this.leftInGroupOuting,
    );
  }

  Map<String, Object?> toJson() => {
    'at': at.toUtc().toIso8601String(),
    'by': by,
    'presence': presence,
    'leftInGroupOuting': leftInGroupOuting,
  };

  Map<String, Object?> toFirestore() => {
    'at': at.toUtc(),
    'by': by,
    'presence': presence,
    'leftInGroupOuting': leftInGroupOuting,
  };

  static DayCheckIn? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, Object?>.from(raw);
    final at = _asDateTime(json['at']);
    if (at == null) return null;
    final by = json['by'];
    final presence = json['presence'];
    return DayCheckIn(
      at: at,
      by: by is String ? by : null,
      presence: presence == 'outside' ? 'outside' : 'inside',
      leftInGroupOuting: json['leftInGroupOuting'] == true,
    );
  }

  static DayCheckIn? fromFirestore(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, Object?>.from(raw);
    final at = _asDateTime(json['at']);
    if (at == null) return null;
    final by = json['by'];
    final presence = json['presence'];
    return DayCheckIn(
      at: at,
      by: by is String ? by : null,
      presence: presence == 'outside' ? 'outside' : 'inside',
      leftInGroupOuting: json['leftInGroupOuting'] == true,
    );
  }

  static DateTime? _asDateTime(Object? value) {
    if (value is DateTime) return value.toUtc();
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    return null;
  }
}

class Attendee {
  const Attendee({
    required this.id,
    required this.eventId,
    required this.name,
    required this.phone,
    required this.email,
    required this.token,
    required this.createdAt,
    this.checkIns = const {},
    this.needsRefreshment = false,
    this.boughtShirt = false,
    this.shirtSize = '',
    this.ministry = '',
    this.notes = '',
    this.paymentMethod = '',
    this.emailSentAt,
  });

  final String id;
  final String eventId;
  final String name;
  final String phone;
  final String email;
  final String token;
  final DateTime createdAt;

  /// Ingresos por día del evento (clave 1-based).
  final Map<int, DayCheckIn> checkIns;

  final bool needsRefreshment;
  final bool boughtShirt;
  final String shirtSize;
  final String ministry;
  final String notes;

  /// Ej. Efectivo, Transferencia. Efectivo = sin correo automático.
  final String paymentMethod;

  /// Cuándo se envió el pase por correo (null = aún no).
  final DateTime? emailSentAt;

  bool get passEmailSent => emailSentAt != null;

  /// Efectivo siempre cuenta como “por enviar” (entrega manual en puerta).
  bool get needsPassDelivery => paysInCash || !passEmailSent;

  /// Solo no-efectivo con correo marcado se muestra como “enviado”.
  bool get showsPassAsSent => !paysInCash && passEmailSent;

  bool get checkedIn => checkIns.isNotEmpty;

  bool checkedInOnDay(int day) => checkIns.containsKey(day);

  DayCheckIn? checkInForDay(int day) => checkIns[day];

  bool isInsideOnDay(int day) {
    final entry = checkIns[day];
    if (entry == null) return false;
    return entry.isInside;
  }

  String get status => checkedIn ? 'checkedIn' : 'pending';

  String get qrPayload => 'cci://pase/$token';

  String get tokenLabel {
    if (token.length != 10) return token;
    return '${token.substring(0, 5)}-${token.substring(5)}';
  }

  String get refreshmentLabel => needsRefreshment ? 'Sí' : 'No';

  String get shirtLabel {
    if (!boughtShirt) return 'No';
    if (shirtSize.trim().isEmpty) return 'Sí';
    return 'Sí · ${shirtSize.trim().toUpperCase()}';
  }

  bool get paysInCash {
    final folded = paymentMethod
        .trim()
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u');
    return folded.contains('efectivo') || folded == 'cash';
  }

  /// Correo automático solo si no es pago en efectivo.
  bool get shouldAutoEmail => !paysInCash;

  String get paymentLabel {
    if (paymentMethod.trim().isEmpty) return 'Sin indicar';
    return paymentMethod.trim();
  }

  /// Líneas cortas para operario / PDF.
  List<String> get opsSummaryLines {
    final lines = <String>[
      'Refrigerio: $refreshmentLabel',
      'Camisa: $shirtLabel',
    ];
    if (paymentMethod.trim().isNotEmpty) {
      lines.add('Pago: $paymentLabel${paysInCash ? ' (confirmar)' : ''}');
    }
    if (ministry.trim().isNotEmpty) {
      lines.add('Ministerio: ${ministry.trim()}');
    }
    if (notes.trim().isNotEmpty) {
      lines.add('Notas: ${notes.trim()}');
    }
    return lines;
  }

  String get opsSummary => opsSummaryLines.join('\n');

  /// Último ingreso registrado (cualquier día).
  DateTime? get checkedInAt {
    if (checkIns.isEmpty) return null;
    return checkIns.values
        .map((entry) => entry.at)
        .reduce((a, b) => a.isAfter(b) ? a : b);
  }

  String? get checkedInBy {
    final at = checkedInAt;
    if (at == null) return null;
    for (final entry in checkIns.entries) {
      if (entry.value.at == at) return entry.value.by;
    }
    return null;
  }

  String daysSummary(int durationDays) {
    if (checkIns.isEmpty) return 'Sin ingresos';
    final parts = <String>[];
    for (var day = 1; day <= durationDays; day++) {
      if (checkedInOnDay(day)) parts.add('Día $day');
    }
    return parts.isEmpty ? 'Sin ingresos' : parts.join(' · ');
  }

  Attendee copyWith({
    String? name,
    String? phone,
    String? email,
    Map<int, DayCheckIn>? checkIns,
    bool? needsRefreshment,
    bool? boughtShirt,
    String? shirtSize,
    String? ministry,
    String? notes,
    String? paymentMethod,
    DateTime? emailSentAt,
    bool clearEmailSentAt = false,
  }) {
    return Attendee(
      id: id,
      eventId: eventId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      token: token,
      createdAt: createdAt,
      checkIns: checkIns ?? this.checkIns,
      needsRefreshment: needsRefreshment ?? this.needsRefreshment,
      boughtShirt: boughtShirt ?? this.boughtShirt,
      shirtSize: shirtSize ?? this.shirtSize,
      ministry: ministry ?? this.ministry,
      notes: notes ?? this.notes,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      emailSentAt: clearEmailSentAt ? null : (emailSentAt ?? this.emailSentAt),
    );
  }

  Attendee withDayCheckIn({
    required int day,
    required DateTime at,
    required String by,
    String presence = 'inside',
    bool leftInGroupOuting = false,
  }) {
    return copyWith(
      checkIns: {
        ...checkIns,
        day: DayCheckIn(
          at: at,
          by: by,
          presence: presence,
          leftInGroupOuting: leftInGroupOuting,
        ),
      },
    );
  }

  Attendee withDayPresence({
    required int day,
    required String presence,
    required String by,
    bool? leftInGroupOuting,
  }) {
    final current = checkIns[day];
    if (current == null) return this;
    return copyWith(
      checkIns: {
        ...checkIns,
        day: current.copyWith(
          presence: presence,
          by: by,
          leftInGroupOuting: leftInGroupOuting,
        ),
      },
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'eventId': eventId,
      'name': name,
      'phone': phone,
      'email': email,
      'token': token,
      'status': status,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'checkIns': {
        for (final entry in checkIns.entries)
          '${entry.key}': entry.value.toJson(),
      },
      'checkedInAt': checkedInAt?.toUtc().toIso8601String(),
      'checkedInBy': checkedInBy,
      'needsRefreshment': needsRefreshment,
      'boughtShirt': boughtShirt,
      'shirtSize': shirtSize,
      'ministry': ministry,
      'notes': notes,
      'paymentMethod': paymentMethod,
      'emailSentAt': emailSentAt?.toUtc().toIso8601String(),
    };
  }

  Map<String, Object?> toFirestore() {
    // No enviar nulls: las rules exigen timestamp si el campo viene,
    // y un null hace fallar el batch (Personas queda vacío al sincronizar).
    return {
      'eventId': eventId,
      'name': name,
      'phone': phone,
      'email': email,
      'token': token,
      'status': status,
      'createdAt': createdAt.toUtc(),
      'checkIns': {
        for (final entry in checkIns.entries)
          '${entry.key}': entry.value.toFirestore(),
      },
      if (checkedInAt != null) 'checkedInAt': checkedInAt!.toUtc(),
      if (checkedInBy != null) 'checkedInBy': checkedInBy,
      'needsRefreshment': needsRefreshment,
      'boughtShirt': boughtShirt,
      'shirtSize': shirtSize,
      'ministry': ministry,
      'notes': notes,
      'paymentMethod': paymentMethod,
      if (emailSentAt != null) 'emailSentAt': emailSentAt!.toUtc(),
    };
  }

  static Attendee? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final json = Map<String, Object?>.from(raw);
    final id = json['id'];
    final name = json['name'];
    final phone = json['phone'];
    final token = json['token'];
    final createdAt = json['createdAt'];
    if (id is! String ||
        name is! String ||
        phone is! String ||
        token is! String ||
        createdAt is! String) {
      return null;
    }
    final created = DateTime.tryParse(createdAt);
    if (created == null) return null;
    final eventId = json['eventId'];
    final email = json['email'];
    return Attendee(
      id: id,
      eventId: eventId is String && eventId.isNotEmpty ? eventId : 'general',
      name: name,
      phone: phone,
      email: email is String ? email.trim().toLowerCase() : '',
      token: token,
      createdAt: created,
      checkIns: _parseCheckIns(json),
      needsRefreshment: _asBool(json['needsRefreshment']),
      boughtShirt: _asBool(json['boughtShirt']),
      shirtSize: _asString(json['shirtSize']),
      ministry: _asString(json['ministry']),
      notes: _asString(json['notes']),
      paymentMethod: _asString(json['paymentMethod']),
      emailSentAt: DayCheckIn._asDateTime(json['emailSentAt']),
    );
  }

  static Attendee? fromFirestore(String id, Map<String, Object?> data) {
    final name = data['name'];
    final phone = data['phone'];
    final token = data['token'];
    final createdAt = DayCheckIn._asDateTime(data['createdAt']);
    if (name is! String ||
        phone is! String ||
        token is! String ||
        createdAt == null) {
      return null;
    }
    final eventId = data['eventId'];
    final email = data['email'];
    return Attendee(
      id: id,
      eventId: eventId is String && eventId.isNotEmpty ? eventId : 'general',
      name: name,
      phone: phone,
      email: email is String ? email.trim().toLowerCase() : '',
      token: token,
      createdAt: createdAt,
      checkIns: _parseCheckIns(data),
      needsRefreshment: _asBool(data['needsRefreshment']),
      boughtShirt: _asBool(data['boughtShirt']),
      shirtSize: _asString(data['shirtSize']),
      ministry: _asString(data['ministry']),
      notes: _asString(data['notes']),
      paymentMethod: _asString(data['paymentMethod']),
      emailSentAt: DayCheckIn._asDateTime(data['emailSentAt']),
    );
  }

  static Map<int, DayCheckIn> _parseCheckIns(Map<String, Object?> data) {
    final result = <int, DayCheckIn>{};
    final raw = data['checkIns'];
    if (raw is Map) {
      raw.forEach((key, value) {
        final day = int.tryParse('$key');
        if (day == null || day < 1) return;
        final entry =
            DayCheckIn.fromJson(value) ?? DayCheckIn.fromFirestore(value);
        if (entry != null) result[day] = entry;
      });
    }
    if (result.isNotEmpty) return result;

    final legacyAt = DayCheckIn._asDateTime(data['checkedInAt']);
    if (legacyAt == null) return const {};
    final by = data['checkedInBy'];
    return {1: DayCheckIn(at: legacyAt, by: by is String ? by : null)};
  }

  static bool _asBool(Object? value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final folded = value.trim().toLowerCase();
      return folded == 'true' ||
          folded == '1' ||
          folded == 'si' ||
          folded == 'sí' ||
          folded == 'yes' ||
          folded == 'x';
    }
    return false;
  }

  static String _asString(Object? value) {
    if (value is String) return value.trim();
    if (value == null) return '';
    return '$value'.trim();
  }
}
