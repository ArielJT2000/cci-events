import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/attendee.dart';
import '../domain/cci_event.dart';
import '../domain/check_in.dart';
import '../domain/csv_import.dart';
import '../domain/registration.dart';

class ImportSummary {
  const ImportSummary({
    required this.added,
    required this.updated,
    required this.duplicatesSkipped,
    required this.errors,
    this.addedAttendees = const [],
  });

  final int added;
  final int updated;
  final int duplicatesSkipped;
  final List<String> errors;
  final List<Attendee> addedAttendees;

  /// Compat: filas que ya existían (ahora se actualizan, no se omiten).
  int get duplicates => updated + duplicatesSkipped;
}

class AttendeeStore extends ChangeNotifier {
  AttendeeStore._({
    required SharedPreferences? preferences,
    required List<Attendee> attendees,
    required List<CciEvent> events,
    required String? selectedEventId,
    required String staffName,
    required bool useCloud,
  }) : _preferences = preferences,
       _attendees = attendees,
       _events = events,
       _selectedEventId = selectedEventId,
       _staffName = staffName,
       _useCloud = useCloud;

  static const _storageKey = 'cci_events_registro';
  static const _attendeesCollection = 'attendees';
  static const _eventsCollection = 'events';

  final SharedPreferences? _preferences;
  final Random _random = Random.secure();
  final bool _useCloud;
  List<Attendee> _attendees;
  List<CciEvent> _events;
  String? _selectedEventId;
  String _staffName;
  Future<void> _write = Future<void>.value();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _attendeesSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eventsSub;
  var _cloudReady = false;

  /// IDs recién importados: el snapshot no debe perderlos hasta que existan
  /// en Firestore (si el write falla o llega un snapshot incompleto).
  final Set<String> _pendingCloudAttendeeIds = {};

  static AttendeeStore memory() {
    return AttendeeStore._(
      preferences: null,
      attendees: [],
      events: [],
      selectedEventId: null,
      staffName: 'Acceso',
      useCloud: false,
    );
  }

  static Future<AttendeeStore> open() async {
    final preferences = await SharedPreferences.getInstance();
    final local = _loadLocal(preferences);
    final store = AttendeeStore._(
      preferences: preferences,
      attendees: local.attendees,
      events: local.events,
      selectedEventId: local.selectedEventId,
      staffName: local.staffName,
      useCloud: true,
    );
    await store._ensureDefaultEventIfNeeded();
    await store._startCloud();
    return store;
  }

  static ({
    List<Attendee> attendees,
    List<CciEvent> events,
    String? selectedEventId,
    String staffName,
  })
  _loadLocal(SharedPreferences preferences) {
    final raw = preferences.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return (
        attendees: <Attendee>[],
        events: <CciEvent>[],
        selectedEventId: null,
        staffName: 'Acceso',
      );
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return (
          attendees: <Attendee>[],
          events: <CciEvent>[],
          selectedEventId: null,
          staffName: 'Acceso',
        );
      }
      final json = Map<String, Object?>.from(decoded);
      final staff = json['staffName'];
      final selected = json['selectedEventId'];
      final attendees = <Attendee>[];
      final rawList = json['attendees'];
      if (rawList is List) {
        for (final item in rawList) {
          final attendee = Attendee.fromJson(item);
          if (attendee != null) attendees.add(attendee);
        }
      }
      final events = <CciEvent>[];
      final rawEvents = json['events'];
      if (rawEvents is List) {
        for (final item in rawEvents) {
          final event = CciEvent.fromJson(item);
          if (event != null) events.add(event);
        }
      }
      return (
        attendees: attendees,
        events: events,
        selectedEventId: selected is String ? selected : null,
        staffName: staff is String && staff.trim().isNotEmpty
            ? staff.trim()
            : 'Acceso',
      );
    } catch (_) {
      return (
        attendees: <Attendee>[],
        events: <CciEvent>[],
        selectedEventId: null,
        staffName: 'Acceso',
      );
    }
  }

  CollectionReference<Map<String, dynamic>> get _attendeesCol =>
      FirebaseFirestore.instance.collection(_attendeesCollection);

  CollectionReference<Map<String, dynamic>> get _eventsCol =>
      FirebaseFirestore.instance.collection(_eventsCollection);

  List<CciEvent> get events {
    final copy = [..._events];
    copy.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(copy);
  }

  String? get selectedEventId => _selectedEventId;

  CciEvent? get selectedEvent {
    final id = _selectedEventId;
    if (id == null) return null;
    for (final event in _events) {
      if (event.id == id) return event;
    }
    return null;
  }

  List<Attendee> get attendees {
    final id = _selectedEventId;
    final filtered = id == null
        ? <Attendee>[]
        : _attendees.where((attendee) => attendee.eventId == id).toList();
    filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(filtered);
  }

  String get staffName => _staffName;

  bool get cloudEnabled => _useCloud && _cloudReady;

  bool get hasEvents => _events.isNotEmpty;

  int get total => attendees.length;

  int get checkedInCount =>
      attendees.where((attendee) => attendee.checkedIn).length;

  int get pendingCount => total - checkedInCount;

  int get emailPendingCount =>
      attendees.where((attendee) => attendee.needsPassDelivery).length;

  int get emailSentCount =>
      attendees.where((attendee) => attendee.showsPassAsSent).length;

  int get cashCount =>
      attendees.where((attendee) => attendee.paysInCash).length;

  int checkedInCountForDay(int day) =>
      attendees.where((attendee) => attendee.checkedInOnDay(day)).length;

  int pendingCountForDay(int day) => total - checkedInCountForDay(day);

  Attendee? findById(String id) {
    for (final attendee in _attendees) {
      if (attendee.id == id) return attendee;
    }
    return null;
  }

  Future<void> _ensureDefaultEventIfNeeded() async {
    if (_events.isNotEmpty) {
      _selectedEventId ??= _events.first.id;
      return;
    }
    if (_attendees.isEmpty) return;
    final legacy = CciEvent(
      id: 'general',
      name: 'Evento general',
      createdAt: DateTime.now(),
    );
    _events = [legacy];
    _selectedEventId = legacy.id;
    _attendees = [
      for (final attendee in _attendees)
        Attendee(
          id: attendee.id,
          eventId: attendee.eventId.isEmpty ? legacy.id : attendee.eventId,
          name: attendee.name,
          phone: attendee.phone,
          email: attendee.email,
          token: attendee.token,
          createdAt: attendee.createdAt,
          checkIns: attendee.checkIns,
          needsRefreshment: attendee.needsRefreshment,
          boughtShirt: attendee.boughtShirt,
          shirtSize: attendee.shirtSize,
          ministry: attendee.ministry,
          notes: attendee.notes,
          paymentMethod: attendee.paymentMethod,
        ),
    ];
    await _persistLocal();
  }

  Future<void> _startCloud() async {
    if (!_useCloud) return;
    try {
      await _migrateLocalIfNeeded();
      _eventsSub = _eventsCol.snapshots().listen(
        (snapshot) {
          final next = <CciEvent>[];
          for (final doc in snapshot.docs) {
            final data = <String, Object?>{};
            doc.data().forEach((key, value) {
              if (value is Timestamp) {
                data[key] = value.toDate().toUtc();
              } else {
                data[key] = value;
              }
            });
            final event = CciEvent.fromFirestore(doc.id, data);
            if (event != null) next.add(event);
          }
          _events = next;
          if (_selectedEventId == null && next.isNotEmpty) {
            _selectedEventId = next.first.id;
          } else if (_selectedEventId != null &&
              next.every((event) => event.id != _selectedEventId)) {
            _selectedEventId = next.isEmpty ? null : next.first.id;
          }
          _cloudReady = true;
          notifyListeners();
          unawaited(_persistLocal());
        },
        onError: (Object error, StackTrace stack) {
          debugPrint('Firestore events error: $error');
        },
      );

      _attendeesSub = _attendeesCol.snapshots().listen(
        (snapshot) {
          final next = <Attendee>[];
          for (final doc in snapshot.docs) {
            final attendee = _fromDoc(doc);
            if (attendee != null) next.add(attendee);
          }
          _attendees = _mergePendingImports(next);
          _cloudReady = true;
          notifyListeners();
          unawaited(_persistLocal());
        },
        onError: (Object error, StackTrace stack) {
          debugPrint('Firestore attendees error: $error');
        },
      );
      _cloudReady = true;
    } catch (error) {
      debugPrint('Firestore start error: $error');
      _cloudReady = false;
    }
  }

  Future<void> _migrateLocalIfNeeded() async {
    // Solo eventos en el primer arranque. Los pases NUNCA se re-suben desde
    // la caché local: si se borran en Firestore, deben quedarse borrados.
    if (_events.isEmpty) return;
    final existingEvents = await _eventsCol.limit(1).get();
    if (existingEvents.docs.isNotEmpty) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final event in _events) {
      batch.set(_eventsCol.doc(event.id), event.toFirestore());
    }
    await batch.commit();
  }

  Attendee? _fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final raw = doc.data();
    if (raw == null) return null;
    final data = <String, Object?>{};
    raw.forEach((key, value) {
      if (value is Timestamp) {
        data[key] = value.toDate().toUtc();
      } else {
        data[key] = value;
      }
    });
    return Attendee.fromFirestore(doc.id, data);
  }

  /// Conserva pases recién importados si el snapshot aún no los trae.
  List<Attendee> _mergePendingImports(List<Attendee> cloud) {
    if (_pendingCloudAttendeeIds.isEmpty) return cloud;
    final byId = {for (final attendee in cloud) attendee.id: attendee};
    final stillPending = <String>{};
    for (final id in _pendingCloudAttendeeIds) {
      if (byId.containsKey(id)) continue;
      stillPending.add(id);
      for (final local in _attendees) {
        if (local.id == id) {
          byId[id] = local;
          break;
        }
      }
    }
    _pendingCloudAttendeeIds
      ..clear()
      ..addAll(stillPending);
    return byId.values.toList();
  }

  Future<CciEvent> createEvent({
    required String name,
    DateTime? startsAt,
    int durationDays = 1,
    bool presenceToggleEnabled = false,
  }) async {
    final cleaned = cleanName(name);
    if (cleaned.length < 2) {
      throw ArgumentError('Escribe el nombre del evento.');
    }
    final event = CciEvent(
      id: randomCode(_random, 12),
      name: cleaned,
      createdAt: DateTime.now(),
      startsAt: startsAt,
      durationDays: durationDays.clamp(1, 30),
      presenceToggleEnabled: presenceToggleEnabled,
    );

    if (_useCloud) {
      try {
        await _eventsCol.doc(event.id).set(event.toFirestore());
      } catch (error) {
        debugPrint('Firestore create event error: $error');
        _events = [event, ..._events];
        _selectedEventId = event.id;
        notifyListeners();
        await _persistLocal();
        return event;
      }
      _selectedEventId = event.id;
      return event;
    }

    _events = [event, ..._events];
    _selectedEventId = event.id;
    notifyListeners();
    await _persistLocal();
    return event;
  }

  Future<void> selectEvent(String eventId) async {
    if (_selectedEventId == eventId) return;
    final exists = _events.any((event) => event.id == eventId);
    if (!exists) return;
    _selectedEventId = eventId;
    notifyListeners();
    await _persistLocal();
  }

  Future<String?> updateEvent(CciEvent event) async {
    final index = _events.indexWhere((item) => item.id == event.id);
    if (index < 0) return 'Evento no encontrado.';

    if (_useCloud) {
      try {
        final data = event.toFirestore();
        if (event.groupOutingEndsAt == null) {
          data['groupOutingEndsAt'] = FieldValue.delete();
        }
        await _eventsCol.doc(event.id).update(data);
      } catch (error) {
        debugPrint('Firestore update event error: $error');
        return 'No se pudo guardar el evento.';
      }
    }

    final next = [..._events];
    next[index] = event;
    _events = next;
    notifyListeners();
    await _persistLocal();
    return null;
  }

  /// Marca outside a todos los que están inside hoy; abre ventana de regreso.
  Future<int> startGroupOuting({
    required int day,
    Duration returnWindow = const Duration(hours: 2),
  }) async {
    final event = selectedEvent;
    if (event == null || !event.presenceToggleEnabled) return 0;
    final endsAt = DateTime.now().add(returnWindow);
    final updatedEvent = event.copyWith(groupOutingEndsAt: endsAt);
    await updateEvent(updatedEvent);

    final who = _staffName.trim().isEmpty ? 'Acceso' : _staffName.trim();
    var count = 0;
    final next = <Attendee>[];
    for (final attendee in _attendees) {
      if (attendee.eventId != event.id) {
        next.add(attendee);
        continue;
      }
      final entry = attendee.checkInForDay(day);
      if (entry == null || !entry.isInside) {
        next.add(attendee);
        continue;
      }
      final updated = attendee.withDayPresence(
        day: day,
        presence: 'outside',
        by: who,
        leftInGroupOuting: true,
      );
      next.add(updated);
      count++;
      if (_useCloud) {
        try {
          await _attendeesCol.doc(updated.id).update({
            'checkIns.$day': updated.checkInForDay(day)!.toFirestore(),
          });
        } catch (error) {
          debugPrint('Firestore group outing error: $error');
        }
      }
    }
    _attendees = next;
    notifyListeners();
    await _persistLocal();
    return count;
  }

  Future<void> endGroupOuting() async {
    final event = selectedEvent;
    if (event == null) return;
    await updateEvent(event.copyWith(clearGroupOutingEndsAt: true));
  }

  int insideCountForDay(int day) {
    final eventId = _selectedEventId;
    if (eventId == null) return 0;
    return _attendees
        .where(
          (a) =>
              a.eventId == eventId &&
              a.checkedInOnDay(day) &&
              a.isInsideOnDay(day),
        )
        .length;
  }

  int outsideCountForDay(int day) {
    final eventId = _selectedEventId;
    if (eventId == null) return 0;
    return _attendees
        .where(
          (a) =>
              a.eventId == eventId &&
              a.checkedInOnDay(day) &&
              !a.isInsideOnDay(day),
        )
        .length;
  }

  /// Borra el evento y todas sus personas (local + Firestore).
  /// Devuelve null si ok, o el mensaje de error.
  Future<String?> deleteEvent(String eventId) async {
    final exists = _events.any((event) => event.id == eventId);
    if (!exists) return 'Ese evento ya no está.';

    if (_useCloud) {
      try {
        final related = await _attendeesCol
            .where('eventId', isEqualTo: eventId)
            .get();
        var batch = FirebaseFirestore.instance.batch();
        var ops = 0;
        Future<void> flush() async {
          if (ops == 0) return;
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }

        for (final doc in related.docs) {
          batch.delete(doc.reference);
          ops++;
          if (ops >= 400) await flush();
        }
        batch.delete(_eventsCol.doc(eventId));
        ops++;
        await flush();
      } catch (error) {
        debugPrint('Firestore delete event error: $error');
        return 'Firestore bloqueó el borrado. Revisa las reglas o la sesión.';
      }
    }

    _events = _events.where((event) => event.id != eventId).toList();
    _attendees = _attendees
        .where((attendee) => attendee.eventId != eventId)
        .toList();
    if (_selectedEventId == eventId) {
      _selectedEventId = _events.isEmpty ? null : _events.first.id;
    }
    notifyListeners();
    await _persistLocal();
    return null;
  }

  Future<AddResult> register({
    required String name,
    required String phone,
    required String email,
    bool needsRefreshment = false,
    bool boughtShirt = false,
    String shirtSize = '',
    String ministry = '',
    String notes = '',
    String paymentMethod = '',
  }) async {
    final eventId = _selectedEventId;
    if (eventId == null) {
      throw StateError('Selecciona o crea un evento primero.');
    }

    final result = addAttendee(
      attendees: _attendees,
      eventId: eventId,
      name: name,
      phone: phone,
      email: email,
      now: DateTime.now(),
      random: _random,
      needsRefreshment: needsRefreshment,
      boughtShirt: boughtShirt,
      shirtSize: shirtSize,
      ministry: ministry,
      notes: notes,
      paymentMethod: paymentMethod,
    );
    final created = result.attendee;
    if (created == null) return result;

    if (_useCloud) {
      try {
        // Unicidad por correo dentro del mismo eventId.
        if (created.email.isNotEmpty) {
          final byEmail = await _attendeesCol
              .where('eventId', isEqualTo: eventId)
              .where('email', isEqualTo: created.email)
              .limit(1)
              .get();
          if (byEmail.docs.isNotEmpty) {
            final duplicate = _fromDoc(byEmail.docs.first);
            if (duplicate != null) {
              return AddResult.duplicate(duplicate, _attendees);
            }
          }
        }
        await _attendeesCol.doc(created.id).set(created.toFirestore());
      } catch (error) {
        debugPrint('Firestore register error: $error');
        _attendees = result.attendees;
        notifyListeners();
        await _persistLocal();
        return result;
      }
      return AddResult.saved(created, [..._attendees, created]);
    }

    _attendees = result.attendees;
    notifyListeners();
    await _persistLocal();
    return result;
  }

  Future<void> updateAttendeeExtras(Attendee updated) async {
    final index = _attendees.indexWhere((item) => item.id == updated.id);
    if (index == -1) return;

    if (_useCloud) {
      try {
        await _attendeesCol.doc(updated.id).update({
          'name': updated.name,
          'needsRefreshment': updated.needsRefreshment,
          'boughtShirt': updated.boughtShirt,
          'shirtSize': updated.shirtSize,
          'ministry': updated.ministry,
          'notes': updated.notes,
          'paymentMethod': updated.paymentMethod,
        });
      } catch (error) {
        debugPrint('Firestore update extras error: $error');
        final next = [..._attendees];
        next[index] = updated;
        _attendees = next;
        notifyListeners();
        await _persistLocal();
        return;
      }
    }

    final next = [..._attendees];
    next[index] = updated;
    _attendees = next;
    notifyListeners();
    await _persistLocal();
  }

  Future<ImportSummary> importCsv(String text) =>
      importParsed(parseAttendeeCsv(text));

  Future<ImportSummary> importParsed(ParsedCsv parsed) async {
    final eventId = _selectedEventId;
    if (eventId == null) {
      return const ImportSummary(
        added: 0,
        updated: 0,
        duplicatesSkipped: 0,
        errors: ['Selecciona o crea un evento primero.'],
      );
    }
    var added = 0;
    var updated = 0;
    var duplicatesSkipped = 0;
    var list = [..._attendees];
    final created = <Attendee>[];
    final patched = <Attendee>[];

    for (final row in parsed.rows) {
      final existing = _matchInList(list, eventId, row.email);
      if (existing != null) {
        final next = existing.copyWith(
          name: row.name,
          needsRefreshment: row.needsRefreshment,
          boughtShirt: row.boughtShirt,
          shirtSize: row.shirtSize,
          ministry: row.ministry,
          notes: row.notes,
          paymentMethod: row.paymentMethod,
        );
        if (!extrasChanged(existing, row) && existing.name == row.name) {
          duplicatesSkipped++;
          continue;
        }
        list = [
          for (final item in list)
            if (item.id == existing.id) next else item,
        ];
        patched.add(next);
        updated++;
        continue;
      }

      final result = addAttendee(
        attendees: list,
        eventId: eventId,
        name: row.name,
        phone: row.phone,
        email: row.email,
        now: DateTime.now(),
        random: _random,
        needsRefreshment: row.needsRefreshment,
        boughtShirt: row.boughtShirt,
        shirtSize: row.shirtSize,
        ministry: row.ministry,
        notes: row.notes,
        paymentMethod: row.paymentMethod,
      );
      if (result.duplicate != null) {
        // Carrera local: tratar como update.
        final dupe = result.duplicate!;
        final next = dupe.copyWith(
          name: row.name,
          needsRefreshment: row.needsRefreshment,
          boughtShirt: row.boughtShirt,
          shirtSize: row.shirtSize,
          ministry: row.ministry,
          notes: row.notes,
          paymentMethod: row.paymentMethod,
        );
        list = [
          for (final item in list)
            if (item.id == dupe.id) next else item,
        ];
        patched.add(next);
        updated++;
        continue;
      }
      final attendee = result.attendee!;
      list = result.attendees;
      created.add(attendee);
      added++;
    }

    // Siempre actualiza la lista local ya: si Firestore falla o el snapshot
    // tarda, Personas no debe quedarse vacía.
    _attendees = list;
    if (created.isNotEmpty || patched.isNotEmpty) {
      _pendingCloudAttendeeIds.addAll(created.map((a) => a.id));
      _pendingCloudAttendeeIds.addAll(patched.map((a) => a.id));
    }
    notifyListeners();
    await _persistLocal();

    if (added == 0 && updated == 0) {
      return ImportSummary(
        added: 0,
        updated: 0,
        duplicatesSkipped: duplicatesSkipped,
        errors: parsed.errors,
        addedAttendees: const [],
      );
    }

    final cloudErrors = <String>[...parsed.errors];
    if (_useCloud) {
      try {
        var batch = FirebaseFirestore.instance.batch();
        var ops = 0;
        Future<void> flush() async {
          if (ops == 0) return;
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }

        for (final attendee in created) {
          batch.set(_attendeesCol.doc(attendee.id), attendee.toFirestore());
          ops++;
          if (ops >= 400) await flush();
        }
        for (final attendee in patched) {
          batch.set(
            _attendeesCol.doc(attendee.id),
            attendee.toFirestore(),
            SetOptions(merge: true),
          );
          ops++;
          if (ops >= 400) await flush();
        }
        await flush();
      } catch (error) {
        debugPrint('Firestore import error: $error');
        cloudErrors.add(
          'Se guardó en este dispositivo, pero falló la nube: $error',
        );
      }
    }

    return ImportSummary(
      added: added,
      updated: updated,
      duplicatesSkipped: duplicatesSkipped,
      errors: cloudErrors,
      addedAttendees: List.unmodifiable(created),
    );
  }

  Attendee? _matchInList(List<Attendee> list, String eventId, String email) {
    if (email.isEmpty) return null;
    for (final attendee in list) {
      if (attendee.eventId != eventId) continue;
      if (attendee.email == email) return attendee;
    }
    return null;
  }

  Future<void> markPassEmailSent(String attendeeId, {DateTime? at}) async {
    final index = _attendees.indexWhere((item) => item.id == attendeeId);
    if (index == -1) return;
    final sentAt = (at ?? DateTime.now()).toUtc();
    final updated = _attendees[index].copyWith(emailSentAt: sentAt);

    if (_useCloud) {
      try {
        await _attendeesCol.doc(attendeeId).update({'emailSentAt': sentAt});
      } catch (error) {
        debugPrint('Firestore emailSentAt error: $error');
        final next = [..._attendees];
        next[index] = updated;
        _attendees = next;
        notifyListeners();
        await _persistLocal();
        return;
      }
    }

    final next = [..._attendees];
    next[index] = updated;
    _attendees = next;
    notifyListeners();
    await _persistLocal();
  }

  Future<CheckInResult> checkIn(
    String rawCode, {
    int? day,
    bool approveReentry = false,
  }) async {
    final event = selectedEvent;
    final eventId = _selectedEventId;
    // Multi-día: no registrar ingresos antes de las 6:00 a.m.
    if (event != null && !event.isCheckInOpen()) {
      return CheckInResult(
        status: CheckInStatus.unknown,
        attendees: _attendees,
        day: day ?? event.suggestedDay(),
      );
    }
    final dayNumber = (day ?? event?.suggestedDay() ?? 1).clamp(
      1,
      event?.days ?? 30,
    );
    final scoped = eventId == null
        ? const <Attendee>[]
        : _attendees.where((attendee) => attendee.eventId == eventId).toList();

    final now = DateTime.now();
    final result = applyCheckIn(
      attendees: scoped,
      rawCode: rawCode,
      staffName: _staffName,
      now: now,
      day: dayNumber,
      presenceToggleEnabled: event?.presenceToggleEnabled ?? false,
      approveReentry: approveReentry,
      groupOutingEndsAt: event?.groupOutingEndsAt,
    );

    // Si no está en el evento activo, busca en todos para dar mejor mensaje.
    if (result.status == CheckInStatus.unknown) {
      final global = applyCheckIn(
        attendees: _attendees,
        rawCode: rawCode,
        staffName: _staffName,
        now: now,
        day: dayNumber,
        presenceToggleEnabled: event?.presenceToggleEnabled ?? false,
        approveReentry: approveReentry,
        groupOutingEndsAt: event?.groupOutingEndsAt,
      );
      if (global.status != CheckInStatus.unknown) {
        return CheckInResult(
          status: CheckInStatus.unknown,
          attendees: _attendees,
          attendee: global.attendee,
          day: dayNumber,
        );
      }
    }

    final mutating =
        result.status == CheckInStatus.admitted ||
        result.status == CheckInStatus.exited ||
        result.status == CheckInStatus.reEntered;

    if (!mutating || result.attendee == null) {
      return CheckInResult(
        status: result.status,
        attendees: _attendees,
        attendee: result.attendee,
        day: dayNumber,
      );
    }

    final updated = result.attendee!;
    final nextAll = [
      for (final attendee in _attendees)
        if (attendee.id == updated.id) updated else attendee,
    ];

    if (_useCloud) {
      try {
        final dayKey = '$dayNumber';
        final checkIn = updated.checkInForDay(dayNumber)!;
        await _attendeesCol.doc(updated.id).update({
          'status': 'checkedIn',
          'checkedInAt': updated.checkedInAt!.toUtc(),
          'checkedInBy': updated.checkedInBy,
          'checkIns.$dayKey': checkIn.toFirestore(),
        });
      } catch (error) {
        debugPrint('Firestore check-in error: $error');
        _attendees = nextAll;
        notifyListeners();
        await _persistLocal();
      }
      // Wallet sync solo en el primer ingreso del día.
      if (result.status == CheckInStatus.admitted) {
        unawaited(
          _syncWalletAfterCheckIn(
            token: updated.token,
            durationDays: event?.days ?? 1,
            day: dayNumber,
          ),
        );
      }
      _attendees = nextAll;
      notifyListeners();
      return CheckInResult(
        status: result.status,
        attendees: nextAll,
        attendee: updated,
        day: dayNumber,
      );
    }

    _attendees = nextAll;
    notifyListeners();
    await _persistLocal();
    return CheckInResult(
      status: result.status,
      attendees: nextAll,
      attendee: updated,
      day: dayNumber,
    );
  }

  Future<void> _syncWalletAfterCheckIn({
    required String token,
    required int durationDays,
    required int day,
  }) async {
    try {
      final callable = FirebaseFunctions.instanceFor(
        region: 'us-central1',
      ).httpsCallable('syncWalletAfterCheckIn');
      await callable.call(<String, dynamic>{
        'token': token,
        'durationDays': durationDays,
        'day': day,
      });
    } catch (error) {
      debugPrint('syncWalletAfterCheckIn error: $error');
    }
  }

  /// Elimina un pase/registro (pendiente o ya ingresado).
  Future<bool> deleteAttendee(String id) async {
    final current = findById(id);
    if (current == null) return false;

    if (_useCloud) {
      try {
        await _attendeesCol.doc(id).delete();
      } catch (error) {
        debugPrint('Firestore delete attendee error: $error');
        return false;
      }
    }

    _attendees = _attendees.where((attendee) => attendee.id != id).toList();
    notifyListeners();
    await _persistLocal();
    return true;
  }

  /// Borra todas las personas del evento seleccionado (ensayos / reset).
  Future<int> clearSelectedEventAttendees() async {
    final eventId = _selectedEventId;
    if (eventId == null) return 0;
    final targets = _attendees
        .where((attendee) => attendee.eventId == eventId)
        .toList();
    if (targets.isEmpty) return 0;

    if (_useCloud) {
      try {
        var batch = FirebaseFirestore.instance.batch();
        var ops = 0;
        Future<void> flush() async {
          if (ops == 0) return;
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }

        for (final attendee in targets) {
          batch.delete(_attendeesCol.doc(attendee.id));
          ops++;
          if (ops >= 400) await flush();
        }
        await flush();
      } catch (error) {
        debugPrint('Firestore clear attendees error: $error');
        return 0;
      }
    }

    _pendingCloudAttendeeIds.clear();
    _attendees = _attendees
        .where((attendee) => attendee.eventId != eventId)
        .toList();
    notifyListeners();
    await _persistLocal();
    return targets.length;
  }

  @Deprecated('Usa deleteAttendee')
  Future<bool> deletePending(String id) => deleteAttendee(id);

  String? eventNameFor(String eventId) {
    for (final event in _events) {
      if (event.id == eventId) return event.name;
    }
    return null;
  }

  Future<void> setStaffName(String value, {bool notify = true}) async {
    final next = value.trim().isEmpty ? 'Acceso' : value.trim();
    if (next == _staffName) return;
    _staffName = next;
    if (notify) notifyListeners();
    await _persistLocal();
  }

  Map<String, Object?> _toJson() {
    return {
      'version': 2,
      'staffName': _staffName,
      'selectedEventId': _selectedEventId,
      'events': _events.map((event) => event.toJson()).toList(),
      'attendees': _attendees.map((attendee) => attendee.toJson()).toList(),
    };
  }

  Future<void> _persistLocal() {
    final preferences = _preferences;
    if (preferences == null) return Future<void>.value();
    final next = _write.catchError((_) {}).then((_) async {
      const encoder = JsonEncoder.withIndent('  ');
      await preferences.setString(_storageKey, encoder.convert(_toJson()));
    });
    _write = next;
    return next;
  }

  @override
  void dispose() {
    unawaited(_attendeesSub?.cancel() ?? Future<void>.value());
    unawaited(_eventsSub?.cancel() ?? Future<void>.value());
    super.dispose();
  }
}
