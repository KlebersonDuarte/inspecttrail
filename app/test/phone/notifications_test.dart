import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/phone/push_service.dart';
import 'package:material_ui/material_ui.dart';

import '../fake_catalog.dart';
import '../fakes.dart';
import 'open_phone.dart';
import 'phone_fixture.dart';
import '../tap.dart';

class FakePush implements PushService {
  FakePush(this.answer);

  PushPermission answer;
  PushPermission onAsk = PushPermission.granted;
  int registrations = 0;
  int departures = 0;
  int clearings = 0;

  final address = StreamController<String>.broadcast();
  final arriving = StreamController<AssignmentNotice>.broadcast();
  final touched = StreamController<AssignmentNotice>.broadcast();

  @override
  Future<PushPermission> permission() async => answer;

  @override
  Future<PushPermission> ask() async => answer = onAsk;

  @override
  Future<void> register() async {
    registrations++;
    address.add('phone-$registrations');
  }

  @override
  Future<void> unregister() async => departures++;

  @override
  Future<void> clear() async => clearings++;

  @override
  Stream<String> get addresses => address.stream;

  @override
  Stream<AssignmentNotice> get arrivals => arriving.stream;

  @override
  Stream<AssignmentNotice> get openings => touched.stream;
}

/// Keeps what the phone tells the server about notifications.
class NoticeServer {
  NoticeServer(this.data);

  Json data;
  bool online = true;
  bool refuses = false;
  final told = <String>[];

  http.Response answer(http.Request request) {
    if (!online) throw http.ClientException('offline');
    final path = request.url.path;
    if (path.contains('/notifications/')) {
      if (refuses) return refusal(503, 'unavailable');
      final id = (jsonDecode(request.body) as Json)['installationId'];
      told.add('${path.endsWith('forget') ? 'forget' : 'keep'} $id');
      return http.Response('{}', 200);
    }
    if (path.endsWith('/me')) return profileOf('technician');
    if (path.endsWith('/sync')) return http.Response(jsonEncode(data), 200);
    return http.Response('{}', 404);
  }
}

Json list(List<Json> assignments) => {
  'technicianId': 't1',
  'sites': [site()],
  'equipment': [equipment(1), equipment(2)],
  'checklists': [checklist()],
  'assignments': assignments,
};

void main() {
  const question = 'Notifications are off';
  const second = (
    assignmentId: 'a-e2',
    title: 'New inspection for you',
    body: 'EQ-000002, due today',
  );

  testWidgets('without Firebase nothing is asked or sent', (tester) async {
    final server = NoticeServer(list([assignment('e1')]));
    await openPhone(tester, server: server.answer);
    expect(find.text(question), findsNothing);
    expect(server.told, isEmpty);
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('the person turns them on and the server learns the address', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.notAsked);
    await openPhone(tester, server: server.answer, push: push);
    expect(push.registrations, 0);

    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(find.text(question), findsNothing);
    expect(server.told, ['keep phone-1']);
  });

  testWidgets('a refusal is respected', (tester) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.notAsked)
      ..onAsk = PushPermission.refused;
    await openPhone(tester, server: server.answer, push: push);
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(find.text(question), findsNothing);
    expect(push.registrations, 0);
    expect(server.told, isEmpty);
  });

  testWidgets('permission given in the Android settings counts on return', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.refused);
    await openPhone(tester, server: server.answer, push: push);
    push.answer = PushPermission.granted;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(server.told, ['keep phone-1']);
  });

  testWidgets('an address that did not pass goes after the next update', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]))..refuses = true;
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    expect(server.told, isEmpty);

    server.refuses = false;
    await tester.pump(const Duration(minutes: 6));
    await tester.pumpAndSettle();
    expect(server.told, ['keep phone-1']);
    await tester.pump(const Duration(minutes: 6));
    await tester.pumpAndSettle();
    expect(server.told, ['keep phone-1']);
  });

  testWidgets('leaving takes the address back before signing out', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(server.told, ['keep phone-1', 'forget phone-1']);
    expect(push.departures, 1);
  });

  testWidgets('leaving without a connection still unregisters the phone', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    server.online = false;
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Email'), findsOneWidget);
    expect(push.departures, 1);
    expect(push.clearings, 1);
  });

  testWidgets('a phone that opens signed out leaves again', (tester) async {
    final server = NoticeServer(list([assignment('e1')]));
    final database = await openPhone(tester, server: server.answer);
    final push = FakePush(PushPermission.granted);
    await tester.pumpWidget(const SizedBox());
    await openPhone(
      tester,
      database: database,
      signIn: FakeSignInService(),
      push: push,
    );
    expect(push.departures, 1);
  });

  testWidgets('a phone that was never used has nothing to leave', (
    tester,
  ) async {
    final fresh = FakePush(PushPermission.granted);
    await openPhone(tester, signIn: FakeSignInService(), push: fresh);
    expect(fresh.departures, 0);
  });

  testWidgets('what arrives with the application open updates the list', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    expect(find.text('EQ-000002'), findsNothing);

    server.data = list([assignment('e1'), assignment('e2')]);
    push.arriving.add(second);
    await tester.pumpAndSettle();
    expect(find.text('EQ-000002'), findsOneWidget);
    expect(find.textContaining('EQ-000002, due today'), findsOneWidget);

    await tester.tap(find.text('See'));
    await tester.pumpAndSettle();
    expect(find.text('Fire extinguisher 2'), findsWidgets);
    expect(find.text('Fire extinguisher 1'), findsNothing);
  });

  testWidgets('a touch downloads the inspection and opens it', (tester) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    server.data = list([assignment('e1'), assignment('e2')]);
    push.touched.add(second);
    await tester.pumpAndSettle();
    expect(find.text('Fire extinguisher 2'), findsWidgets);
    expect(find.text('Fire extinguisher 1'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  for (final oldFirst in [false, true]) {
    testWidgets('two drafts opened in a row do not mix, old first: $oldFirst', (
      tester,
    ) async {
      final server = NoticeServer(list([assignment('e1'), assignment('e2')]));
      final push = FakePush(PushPermission.granted);
      final database = await openPhone(
        tester,
        server: server.answer,
        push: push,
      );
      final store = InspectionStore(database, FakeDeviceKey());
      await store.start('e1', 't1', now);
      final old = await store.start(
        'e2',
        't1',
        now.subtract(const Duration(days: 400)),
      );
      await store.saveAnswer(answer(old, 'v1-pin', value: failValue));
      await database.customStatement(
        "UPDATE inspections SET assignment_id = 'long-ago' WHERE id = ?",
        [old],
      );
      await tester.pumpAndSettle();
      const first = (assignmentId: 'a-e1', title: 'First', body: '');
      const earlier = 'These answers are from an earlier assignment';

      for (final notice in oldFirst ? [second, first] : [first, second]) {
        push.touched.add(notice);
        await tester.pumpAndSettle();
        final isOld = notice == second;
        expect(find.text(earlier), isOld ? findsOneWidget : findsNothing);
        expect(
          find.text('Question 1 of 3'),
          isOld ? findsNothing : findsOneWidget,
        );
      }
    });
  }

  testWidgets('a late list does not take the person from the work', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    Completer<void>? hold;
    await openPhone(
      tester,
      server: (request) async {
        await hold?.future;
        return server.answer(request);
      },
      push: push,
    );
    server.data = list([assignment('e1'), assignment('e2')]);
    hold = Completer();
    push.touched.add(second);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('EQ-000001'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    hold.complete();
    await tester.pumpAndSettle();

    expect(find.text('Fire extinguisher 1'), findsWidgets);
    expect(find.text('Fire extinguisher 2'), findsNothing);
    await tester.tap(find.text('See'));
    await tester.pumpAndSettle();
    expect(find.text('Fire extinguisher 2'), findsWidgets);
  });

  testWidgets('a touch on something that left the list explains it', (
    tester,
  ) async {
    final server = NoticeServer(list([assignment('e1')]));
    final push = FakePush(PushPermission.granted);
    await openPhone(tester, server: server.answer, push: push);
    push.touched.add(second);
    await tester.pumpAndSettle();
    expect(
      find.text('This inspection is no longer on your list.'),
      findsOneWidget,
    );

    server.online = false;
    push.touched.add(second);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('appears when the list is updated'),
      findsOneWidget,
    );
  });

  testWidgets('the question fits a small phone with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openPhone(
      tester,
      size: const Size(320, 640),
      server: NoticeServer(list([assignment('e1')])).answer,
      push: FakePush(PushPermission.notAsked),
    );
    expect(find.text(question), findsOneWidget);
    expect(tester.takeException(), isNull);
    await expectEveryControlNamed(tester);
  });
}
