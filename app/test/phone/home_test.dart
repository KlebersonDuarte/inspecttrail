import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:material_ui/material_ui.dart';

import '../fakes.dart';
import 'open_phone.dart';
import 'phone_fixture.dart';

void main() {
  final offline = find.text(
    SessionProblem.noConnection.message(AppKind.technician),
  );

  http.Response noNetwork(http.Request _) =>
      throw http.ClientException('offline');

  testWidgets('own inspections hang by due date', (tester) async {
    await openPhone(tester);

    expect(find.text('3 inspections, 2 to do now'), findsOneWidget);
    expect(find.text('2 days overdue'), findsOneWidget);
    expect(find.text('12 Quay Street, dock B'), findsOneWidget);
    expect(find.textContaining('Updated '), findsOneWidget);
    expect(
      tester.getCenter(find.text('EQ-000001')).dy,
      lessThan(tester.getCenter(find.text('EQ-000002')).dy),
    );
    expect(find.text('EQ-000003'), findsNothing);
  });

  testWidgets('a started inspection hangs first', (tester) async {
    final database = await openPhone(tester);
    final store = InspectionStore(database, FakeDeviceKey());
    await store.start('e2', 't1', now);
    await tester.pumpAndSettle();

    expect(find.text('Continue this inspection'), findsOneWidget);
    expect(
      tester.getCenter(find.text('EQ-000002')).dy,
      lessThan(tester.getCenter(find.text('EQ-000001')).dy),
    );
  });

  testWidgets('the clock of the phone stays readable after the scanner', (
    tester,
  ) async {
    await openPhone(tester);
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
    await tester.tap(find.text('Scan equipment'));
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.light);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(SystemChrome.latestStyle, SystemUiOverlayStyle.dark);
  });

  testWidgets('new inspections appear after pulling down', (tester) async {
    final server = technicianServer()..assignments.clear();
    await openPhone(tester, server: server.answer);
    expect(find.text('Nothing to inspect'), findsOneWidget);

    server.assignments.addAll(technicianServer().assignments);
    await tester.fling(
      find.text('Nothing to inspect'),
      const Offset(0, 400),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('the first download offers another attempt', (tester) async {
    final server = technicianServer();
    var online = false;
    await openPhone(
      tester,
      server: (request) => online || request.url.path.endsWith('/me')
          ? server.answer(request)
          : noNetwork(request),
    );
    expect(offline, findsOneWidget);

    online = true;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('pulling down offline keeps the list and says so', (
    tester,
  ) async {
    final server = technicianServer();
    var online = true;
    await openPhone(
      tester,
      server: (request) => online ? server.answer(request) : noNetwork(request),
    );

    online = false;
    await tester.fling(find.text('EQ-000001'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
    expect(offline, findsOneWidget);
    expect(find.textContaining('No connection. Updated'), findsOneWidget);
  });

  testWidgets('opens without a network after the first download', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tester.pumpWidget(const SizedBox());

    await openPhone(tester, database: database, server: noNetwork);

    expect(find.text('Hello, Ana Demo'), findsOneWidget);
    expect(find.text('EQ-000001'), findsOneWidget);
    expect(find.textContaining('No connection. Updated'), findsOneWidget);
  });

  for (final (name, finished) in [('nothing', false), ('sent work', true)]) {
    testWidgets('after another person, a phone with $name asks for the list', (
      tester,
    ) async {
      final database = await openPhone(tester);
      await tester.pumpWidget(const SizedBox());
      if (finished) {
        final store = InspectionStore(database, FakeDeviceKey());
        final id = await store.start('e4', 't1', now);
        await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
        await store.explainAbsence(id, 'Closed');
        await store.finish(id, now);
        await DeliveryStore(database)
            .markSent(id, now, receiptFor(id, const []));
      }
      await DownloadStore(database).apply(phoneData(technician: 't2'), now);

      var online = false;
      final server = technicianServer();
      await openPhone(
        tester,
        database: database,
        server: (request) =>
            online ? server.answer(request) : noNetwork(request),
      );
      expect(find.text('Nothing to inspect'), findsNothing);
      expect(find.text('Everything is done'), findsNothing);
      expect(offline, findsOneWidget);

      online = true;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('EQ-000001'), findsOneWidget);
      expect(offline, findsNothing);
    });
  }

  testWidgets('the list follows the day of the clock', (tester) async {
    var clock = DateTime(2026, 12, 22, 23, 59, 40);
    await openPhone(tester, clock: () => clock);
    expect(find.text('Due today'), findsWidgets);
    final before = find.text('Due today').evaluate().length;

    clock = DateTime(2026, 12, 23, 0, 0, 40);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Due today').evaluate().length, isNot(before));
  });

  testWidgets('a deactivated technician leaves at the next download', (
    tester,
  ) async {
    final signIn = FakeSignInService(signedIn: true);
    final database = await openPhone(tester, signIn: signIn);
    await tester.pumpWidget(const SizedBox());

    await openPhone(
      tester,
      database: database,
      signIn: signIn,
      server: (_) => refusal(403, 'user_inactive'),
    );

    expect(
      find.text(SessionProblem.inactive.message(AppKind.technician)),
      findsOneWidget,
    );
    expect(await database.select(database.savedProfiles).get(), isEmpty);
  });

  testWidgets('signing out warns about inspections that were not sent', (
    tester,
  ) async {
    final database = await openPhone(tester);
    final store = InspectionStore(database, FakeDeviceKey());
    final id = await store.start('e4', 't1', now);
    await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('1 inspection was not sent'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Ana Demo'), findsOneWidget);

    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, Ana Demo'), findsNothing);
    expect(await database.select(database.inspections).get(), hasLength(1));
  });

  testWidgets('a checklist with one item is not described in the plural', (
    tester,
  ) async {
    await openPhone(
      tester,
      server: (request) => request.url.path.endsWith('/me')
          ? profileOf('technician')
          : http.Response(
              jsonEncode({
                'technicianId': 't1',
                'sites': [site()],
                'equipment': [equipment(1)],
                'checklists': [
                  checklist(items: [item('pin')]),
                ],
                'assignments': [assignment('e1')],
              }),
              200,
            ),
    );
    expect(find.text('Fire extinguisher, 1 item to check'), findsOneWidget);
  });
}
