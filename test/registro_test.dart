import 'package:cci_events/domain/attendee.dart';
import 'package:cci_events/domain/cci_event.dart';
import 'package:cci_events/domain/check_in.dart';
import 'package:cci_events/domain/csv_import.dart';
import 'package:cci_events/domain/phone.dart';
import 'package:cci_events/data/attendee_store.dart';
import 'package:cci_events/services/pass_pdf.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<AttendeeStore> _storeWithEvent({int durationDays = 1}) async {
  final store = AttendeeStore.memory();
  await store.createEvent(name: 'Prueba CCI', durationDays: durationDays);
  return store;
}

void main() {
  test('multi-día abre check-in a las 6:00 a.m.; un día siempre abierto', () {
    final multi = CciEvent(
      id: 'e1',
      name: 'Cumbre',
      createdAt: DateTime.utc(2026, 1, 1),
      startsAt: DateTime.utc(2026, 3, 4),
      durationDays: 2,
    );
    final single = multi.copyWith(durationDays: 1);
    expect(single.isCheckInOpen(now: DateTime(2026, 3, 4, 3, 0)), isTrue);
    expect(multi.isCheckInOpen(now: DateTime(2026, 3, 4, 3, 0)), isFalse);
    expect(multi.isCheckInOpen(now: DateTime(2026, 3, 4, 5, 0)), isFalse);
    expect(multi.isCheckInOpen(now: DateTime(2026, 3, 4, 6, 0)), isTrue);
    // Antes de las 6 a.m. del 5-mar cuenta como día 1 (rollover 6:00).
    expect(multi.suggestedDay(now: DateTime(2026, 3, 5, 5, 30)), 1);
    expect(multi.suggestedDay(now: DateTime(2026, 3, 5, 6, 0)), 2);
  });

  test('un pase solo ingresa una vez el mismo día', () async {
    final store = await _storeWithEvent();
    final saved = await store.register(
      name: 'Ana López',
      phone: '55 1234 5678',
      email: 'ana@correo.com',
    );
    final attendee = saved.attendee;
    expect(attendee, isNotNull);
    expect(attendee!.phone, '525512345678');
    expect(attendee.email, 'ana@correo.com');
    expect(attendee.eventId, store.selectedEventId);

    final first = await store.checkIn(attendee.tokenLabel, day: 1);
    expect(first.status, CheckInStatus.admitted);
    expect(first.attendee!.checkInForDay(1)?.by, 'Acceso');

    final second = await store.checkIn('cci://pase/${attendee.token}', day: 1);
    expect(second.status, CheckInStatus.alreadyUsed);
    expect(
      second.attendee!.checkInForDay(1)?.at,
      first.attendee!.checkInForDay(1)?.at,
    );
    expect(store.checkedInCount, 1);
  });

  test('en eventos de 3 días el mismo QR sirve cada día', () async {
    final store = await _storeWithEvent(durationDays: 3);
    final saved = await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    final token = saved.attendee!.qrPayload;

    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.admitted);
    expect(
      (await store.checkIn(token, day: 1)).status,
      CheckInStatus.alreadyUsed,
    );
    expect((await store.checkIn(token, day: 2)).status, CheckInStatus.admitted);
    expect((await store.checkIn(token, day: 3)).status, CheckInStatus.admitted);
    expect(store.checkedInCountForDay(1), 1);
    expect(store.checkedInCountForDay(2), 1);
    expect(store.checkedInCountForDay(3), 1);
  });

  test('permite mismo nombre/celular; no duplica el correo', () async {
    final store = await _storeWithEvent();
    await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    final samePhoneOtherEmail = await store.register(
      name: 'Ana López',
      phone: '+52 55 1234 5678',
      email: 'otra@correo.com',
    );
    expect(samePhoneOtherEmail.attendee, isNotNull);
    expect(store.total, 2);

    final againEmail = await store.register(
      name: 'Otra',
      phone: '5599998888',
      email: 'ANA@correo.com',
    );
    expect(againEmail.duplicate, isNotNull);
    expect(store.total, 2);
  });

  test('permite el mismo celular en otro evento', () async {
    final store = await _storeWithEvent();
    await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    await store.createEvent(name: 'Segundo evento');
    final again = await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    expect(again.attendee, isNotNull);
    expect(store.total, 1);
    expect(store.events, hasLength(2));
  });

  test('normaliza Honduras con lada 504', () async {
    final store = await _storeWithEvent();
    final saved = await store.register(
      name: 'Ariel Trochez',
      phone: normalizePhone('94757562', dialCode: '504'),
      email: 'ariel@correo.com',
    );
    expect(saved.attendee!.phone, '50494757562');
  });

  test('rechaza un código desconocido', () async {
    final store = await _storeWithEvent();
    final result = await store.checkIn('cci://pase/AAAAAAAAAA');
    expect(result.status, CheckInStatus.unknown);
  });

  test('con presencia el QR alterna dentro ↔ fuera', () async {
    final store = AttendeeStore.memory();
    await store.createEvent(
      name: 'Con toggle',
      presenceToggleEnabled: true,
    );
    final saved = await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    final token = saved.attendee!.qrPayload;

    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.admitted);
    expect(store.insideCountForDay(1), 1);

    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.exited);
    expect(store.outsideCountForDay(1), 1);
    expect(store.insideCountForDay(1), 0);

    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.reEntered);
    expect(store.insideCountForDay(1), 1);
  });

  test('salida grupal marca fuera y pide aprobación fuera de ventana', () async {
    final store = AttendeeStore.memory();
    await store.createEvent(
      name: 'Traslado',
      presenceToggleEnabled: true,
    );
    final saved = await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    final token = saved.attendee!.qrPayload;
    await store.checkIn(token, day: 1);

    final count = await store.startGroupOuting(
      day: 1,
      returnWindow: const Duration(hours: 2),
    );
    expect(count, 1);
    expect(store.outsideCountForDay(1), 1);
    expect(store.selectedEvent!.hasActiveGroupOuting, isTrue);

    // Dentro de ventana + salió en el bulk → reingreso libre.
    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.reEntered);

    await store.checkIn(token, day: 1); // sale individual
    await store.endGroupOuting();
    // Sin ventana activa (null) → toggle libre.
    expect((await store.checkIn(token, day: 1)).status, CheckInStatus.reEntered);

    // Simula ventana vencida: fuerza endsAt en el pasado.
    final event = store.selectedEvent!;
    await store.updateEvent(
      event.copyWith(
        groupOutingEndsAt: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    );
    await store.checkIn(token, day: 1); // outside
    expect(
      (await store.checkIn(token, day: 1)).status,
      CheckInStatus.needsApproval,
    );
    expect(
      (await store.checkIn(token, day: 1, approveReentry: true)).status,
      CheckInStatus.reEntered,
    );
  });

  test('lee un csv con encabezado y omite filas inválidas', () {
    const csv = '''
nombre,celular,correo
Ana López,5512345678,ana@correo.com
Luis Pérez,5511112222,luis@correo.com
,5510000000,x@correo.com
Marta Díaz,123,marta@correo.com
Pedro,5512223333,no-es-correo
''';
    final parsed = parseAttendeeCsv(csv);
    expect(parsed.rows, hasLength(2));
    expect(parsed.rows.first.email, 'ana@correo.com');
    expect(parsed.rows.last.phone, '525511112222');
    expect(parsed.errors.length, greaterThanOrEqualTo(2));
  });

  test('acepta punto y coma y un archivo sin encabezado', () {
    const csv = 'nombre;celular;correo\nAna;5512345678;ana@correo.com\n';
    final withHeader = parseAttendeeCsv(csv);
    expect(withHeader.rows.single.name, 'Ana');

    const plain = 'Luis Pérez,5511112222,luis@correo.com\n';
    final withoutHeader = parseAttendeeCsv(plain);
    expect(withoutHeader.rows.single.name, 'Luis Pérez');
    expect(withoutHeader.rows.single.email, 'luis@correo.com');
  });

  test('lee columnas extras del csv diario', () {
    const csv = '''
nombre,celular,correo,refrigerio,camisa,talla,ministerio,notas,metodo_pago
Ana López,5512345678,ana@correo.com,si,si,M,Jóvenes,VIP,Efectivo
''';
    final parsed = parseAttendeeCsv(csv);
    final row = parsed.rows.single;
    expect(row.needsRefreshment, isTrue);
    expect(row.boughtShirt, isTrue);
    expect(row.shirtSize, 'M');
    expect(row.ministry, 'Jóvenes');
    expect(row.notes, 'VIP');
    expect(row.paysInCash, isTrue);
  });

  test('lee export Fluent Forms Name / Número telefónico', () {
    const csv = '''
Name,"Correo electrónico","Número telefónico","Celebración a la que asiste",Inscripción,"¿Desea incluir almuerzo? (Opcional)","Método de pago","Adj. Comprobante","Fecha de creación de envío"
"Prueba Muestra",ccisanpedrosula@gmail.com,'+50494757560,"Domingo 9:00 a.m.",Participante,no,Transferencia,https://example.com,"2026-10-30 11:32:21"
"Ariel Trochez",arielproyects@gmail.com,'+50494757562,"Domingo 9:00 a.m.",Staff,,Transferencia,https://example.com,"2026-10-30 11:30:17"
"Ariel Trochez",arielproyects@gmail.com,'+50494757562,"Domingo 11:30 a.m.",Participante,Si,Efectivo,,"2026-10-30 11:29:30"
''';
    final parsed = parseAttendeeCsv(csv);
    expect(parsed.errors, isEmpty);
    expect(parsed.rows, hasLength(2));
    final prueba = parsed.rows.firstWhere((r) => r.name == 'Prueba Muestra');
    expect(prueba.phone, '50494757560');
    expect(prueba.email, 'ccisanpedrosula@gmail.com');
    expect(prueba.needsRefreshment, isFalse);
    expect(prueba.paymentMethod, 'Transferencia');
    expect(prueba.ministry, 'Participante');
    expect(prueba.notes, contains('Domingo'));

    final ariel = parsed.rows.firstWhere((r) => r.name == 'Ariel Trochez');
    expect(ariel.paysInCash, isTrue);
    expect(ariel.needsRefreshment, isTrue);
    expect(ariel.ministry, 'Participante');
  });

  test('si llena 2 veces gana la última fila del csv', () {
    const csv = '''
nombre,celular,correo,refrigerio,metodo_pago
Ana López,5512345678,ana@correo.com,no,Transferencia
Ana López,5512345678,ana@correo.com,si,Efectivo
''';
    final parsed = parseAttendeeCsv(csv);
    expect(parsed.rows, hasLength(1));
    expect(parsed.rows.single.needsRefreshment, isTrue);
    expect(parsed.rows.single.paysInCash, isTrue);
  });

  test('pago en efectivo no entra a la cola de correo', () async {
    final store = await _storeWithEvent();
    const csv = '''
nombre,celular,correo,metodo_pago
Ana López,5512345678,ana@correo.com,Efectivo
Luis Pérez,5511112222,luis@correo.com,Transferencia
''';
    final summary = await store.importCsv(csv);
    expect(summary.added, 2);
    final auto = summary.addedAttendees.where((a) => a.shouldAutoEmail);
    final cash = summary.addedAttendees.where((a) => a.paysInCash);
    expect(auto, hasLength(1));
    expect(auto.single.email, 'luis@correo.com');
    expect(cash, hasLength(1));
  });

  test('import crea nuevos y actualiza existentes sin duplicar', () async {
    final store = await _storeWithEvent();
    await store.register(
      name: 'Ana López',
      phone: '5512345678',
      email: 'ana@correo.com',
    );
    const csv = '''
nombre,celular,correo,refrigerio,camisa,talla,ministerio,notas
Ana López,5512345678,ana@correo.com,si,si,L,Jóvenes,mesa 2
Luis Pérez,5511112222,luis@correo.com,no,no,,Alabanza,
''';
    final summary = await store.importCsv(csv);
    expect(summary.added, 1);
    expect(summary.updated, 1);
    expect(summary.addedAttendees, hasLength(1));
    expect(summary.addedAttendees.single.name, 'Luis Pérez');
    expect(store.total, 2);

    final ana = store.attendees.firstWhere((a) => a.email == 'ana@correo.com');
    expect(ana.needsRefreshment, isTrue);
    expect(ana.boughtShirt, isTrue);
    expect(ana.shirtSize, 'L');
    expect(ana.ministry, 'Jóvenes');
    expect(ana.notes, 'mesa 2');
    final tokenBefore = ana.token;

    final again = await store.importCsv(csv);
    expect(again.added, 0);
    expect(again.updated, 0);
    expect(
      store.attendees.firstWhere((a) => a.email == 'ana@correo.com').token,
      tokenBefore,
    );
  });

  test('arma el pdf del pase', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final logo = await rootBundle.load('assets/brand/logo_cci_globo.png');
    final bytes = await buildPassPdf(
      attendee: Attendee(
        id: 'id',
        eventId: 'evt',
        name: 'Ana López',
        phone: '525512345678',
        email: 'ana@correo.com',
        token: 'ABCD2EFGH3',
        createdAt: DateTime.utc(2026, 10, 28),
        needsRefreshment: true,
        boughtShirt: true,
        shirtSize: 'M',
        ministry: 'Jóvenes',
      ),
      logoBytes: logo.buffer.asUint8List(),
    );
    expect(bytes.length, greaterThan(500));
  });
}
