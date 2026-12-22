import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'fake_catalog.dart';
import 'fakes.dart';

void main() {
  FakeCatalog technician() => FakeCatalog(role: 'technician', name: 'Ana Demo');

  testWidgets('own inspections hang by due date', (tester) async {
    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: technician().answer,
    );

    expect(find.text('3 inspections, 2 to do now'), findsOneWidget);
    expect(find.text('2 days overdue'), findsOneWidget);
    expect(find.text('12 Quay Street, dock B'), findsOneWidget);
    expect(
      tester.getCenter(find.text('EQ-000001')).dy,
      lessThan(tester.getCenter(find.text('EQ-000002')).dy),
    );
    expect(find.text('EQ-000003'), findsNothing);
  });

  testWidgets('new inspections appear after pulling down', (tester) async {
    final server = technician()..assignments.clear();
    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: server.answer,
    );
    expect(find.text('Nothing to inspect'), findsOneWidget);

    server.assignments.addAll(technician().assignments);
    await tester.fling(
      find.text('Nothing to inspect'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('a failure offers another attempt', (tester) async {
    final server = technician();
    var online = false;
    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: (request) => online || request.url.path.endsWith('/me')
          ? server.answer(request)
          : throw http.ClientException('offline'),
    );
    expect(
      find.text('No connection. Check your internet and try again.'),
      findsOneWidget,
    );

    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('pulling down offline keeps the list and says so', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = technician();
    var online = true;
    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: (request) => online
          ? server.answer(request)
          : throw http.ClientException('offline'),
    );

    online = false;
    await tester.fling(find.text('EQ-000001'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
    expect(
      find.text('No connection. Check your internet and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('large text fits a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: technician().answer,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
