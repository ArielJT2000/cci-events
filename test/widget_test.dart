import 'package:cci_events/app/cci_app.dart';
import 'package:cci_events/app/theme.dart';
import 'package:cci_events/data/attendee_store.dart';
import 'package:cci_events/domain/event_info.dart';
import 'package:cci_events/ui/scope.dart';
import 'package:cci_events/ui/shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el splash muestra la marca CCI SPS', (tester) async {
    final store = AttendeeStore.memory();
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      AttendeesScope(store: store, child: const CciApp()),
    );
    await tester.pump();
    expect(find.text(EventInfo.church), findsOneWidget);
    expect(find.text(EventInfo.location), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
  });

  testWidgets('el home muestra CCI Eventos', (tester) async {
    final store = AttendeeStore.memory();
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      AttendeesScope(
        store: store,
        child: MaterialApp(theme: buildCciTheme(), home: const HomeShell()),
      ),
    );
    expect(find.text(EventInfo.brand), findsOneWidget);
    expect(find.text('Escanear ingreso'), findsOneWidget);
    expect(find.text('Registrar persona'), findsOneWidget);
  });
}
