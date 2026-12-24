import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inspecttrail/src/api_client.dart';
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/design/motion.dart';
import 'package:inspecttrail/src/phone/background_sending.dart';
import 'package:inspecttrail/src/phone/evidence/device_key.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/phone_routes.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:inspecttrail/src/phone/store/phone_profile_store.dart';
import 'package:inspecttrail/src/session/profile.dart';
import 'package:inspecttrail/src/phone/work.dart';
import 'package:inspecttrail/src/session/session.dart';
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:inspecttrail/src/session/sign_in_service.dart';
import 'package:inspecttrail/src/today.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast.dart';
import '../fake_catalog.dart';
import '../fakes.dart';
import 'open_phone.dart';
import 'phone_fixture.dart';

typedef Answering = FutureOr<http.Response> Function(http.Request request);

void main() {
  const waitingTitle = 'Finished, waiting to be sent';
  const sentTitle = 'Sent to the server';

  /// A phone with the list of the server and inspections finished offline.
  Future<(PhoneDatabase, List<String>)> finishedOffline(
    FakeCatalog server, {
    List<String> equipment = const ['e4'],
  }) async {
    final database = memoryDatabase();
    addTearDown(database.close);
    final data = server.answer(
      http.Request('GET', Uri.parse('http://api.test/api/v1/sync')),
    );
    await DownloadStore(database).apply(
      PhoneData.fromJson(jsonDecode(data.body) as Json),
      now,
      version: data.headers['etag'],
    );
    await PhoneProfileStore(database).save(
      const Profile(id: 't1', displayName: 'Ana Demo', role: Role.technician),
    );
    final store = InspectionStore(database, FakeDeviceKey());
    final ids = <String>[];
    for (final item in equipment) {
      final id = await store.start(item, 't1', now);
      await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
      await store.explainAbsence(id, 'Site is closed');
      await store.finish(id, now.add(Duration(minutes: ids.length)));
      ids.add(id);
    }
    return (database, ids);
  }

  Future<List<Inspection>> kept(PhoneDatabase database) =>
      database.select(database.inspections).get();

  Future<Set<Delivery>> deliveriesOf(PhoneDatabase database) async => {
    for (final row in await kept(database)) row.delivery,
  };

  testWidgets('finished work is sent when the application opens', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(server);
    await openPhone(tester, server: server.answer, database: database);

    expect(server.submitted, ids);
    expect(find.text(waitingTitle), findsNothing);
    await tester.scrollUntilVisible(find.text(sentTitle), 200);
    expect(find.textContaining('Sent today at'), findsOneWidget);
    expect(tester.getTopLeft(find.text(sentTitle)).dx, 20);
  });

  testWidgets('the sending continues by itself when the network returns', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(server);
    var online = false;
    await openPhone(
      tester,
      database: database,
      server: (request) => online
          ? server.answer(request)
          : throw http.ClientException('offline'),
    );
    expect(find.textContaining('No connection. Updated'), findsOneWidget);
    expect(await deliveriesOf(database), {Delivery.waiting});

    online = true;
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(server.submitted, ids);
    expect(await deliveriesOf(database), {Delivery.sent});
  });

  testWidgets('after a long time offline the sending takes a minute at most', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(server);
    var online = false;
    await openPhone(
      tester,
      database: database,
      server: (request) => online
          ? server.answer(request)
          : throw http.ClientException('offline'),
    );
    for (var second = 0; second < 1560; second += 5) {
      await tester.pump(const Duration(seconds: 5));
    }
    expect(server.submitted, isEmpty);

    online = true;
    await tester.pump(const Duration(seconds: 61));
    await tester.pumpAndSettle();
    expect(server.submitted, ids);
  });

  testWidgets('twenty inspections arrive once with a connection that drops', (
    tester,
  ) async {
    final server = technicianServer();
    final panels = [for (var i = 0; i < 20; i++) i.isEven ? 'e4' : 'e7'];
    final (database, ids) = await finishedOffline(server, equipment: panels);
    var request = 0;
    await openPhone(
      tester,
      database: database,
      server: (sent) {
        request++;
        if (request % 5 == 0) throw http.ClientException('before');
        final answer = server.answer(sent);
        if (request % 7 == 3) throw http.ClientException('after');
        return answer;
      },
    );

    for (var attempt = 0; attempt < 60; attempt++) {
      if (!(await deliveriesOf(database)).contains(Delivery.waiting)) break;
      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();
    }
    expect(server.submitted, unorderedEquals(ids));
    expect(await deliveriesOf(database), {Delivery.sent});
  });

  for (final (name, answer) in [
    ('a hotel page', () => http.Response('<html>Welcome</html>', 200)),
    ('a hotel sign-in', () => http.Response('<html>Sign in</html>', 401)),
    ('a proxy that blocks', () => http.Response('Blocked', 403)),
    ('a missing address', () => http.Response('', 404)),
    ('a server in trouble', () => http.Response('', 500)),
    (
      'another inspection',
      () => http.Response(
        jsonEncode({
          'id': 'other',
          'missingFiles': <String>[],
          'receipt': FakeCatalog.receipt('other', const []),
        }),
        200,
      ),
    ),
  ]) {
    testWidgets('$name does not count as sent or refused', (tester) async {
      final (database, _) = await finishedOffline(technicianServer());
      await openPhone(tester, database: database, server: (_) => answer());

      expect(find.text('Hello, Ana Demo'), findsOneWidget);
      expect(find.textContaining('The server did not answer'), findsOneWidget);
      expect(await deliveriesOf(database), {Delivery.waiting});
    });
  }

  testWidgets('one refused inspection does not hold the others', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(
      server,
      equipment: ['e4', 'e7', 'e10'],
    );
    server.nextChange = refusal(422, 'checklist_mismatch');
    await openPhone(tester, server: server.answer, database: database);

    expect(server.submitted, ids.skip(1));
    await tester.scrollUntilVisible(
      find.text('Not accepted by the server'),
      200,
    );
    await tester.scrollUntilVisible(find.text('EQ-000004'), 100);
    await tester.tap(find.text('EQ-000004'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Refused: checklist_mismatch.'), findsOneWidget);

    await tester.tap(find.text('Send again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your supervisor can see it'), findsOneWidget);
    expect(server.submitted.toSet(), ids.toSet());
  });

  testWidgets('an old inspection that cannot be sealed does not hold others', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(
      server,
      equipment: ['e4', 'e7'],
    );
    await database.customStatement(
      'UPDATE inspections SET seal = NULL, document = NULL WHERE id = ?',
      [ids.first],
    );
    final key = FakeDeviceKey()..broken = true;
    await openPhone(
      tester,
      server: server.answer,
      database: database,
      key: key,
    );
    expect(server.submitted, [ids.last]);
    expect(
      find.textContaining('The phone could not seal an inspection'),
      findsOneWidget,
    );

    key.broken = false;
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();
    expect(server.submitted.toSet(), ids.toSet());
  });

  testWidgets('one inspection that breaks the server does not hold others', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(
      server,
      equipment: ['e4', 'e7'],
    );
    await openPhone(
      tester,
      database: database,
      server: (request) => request.url.path.contains(ids.first)
          ? http.Response('', 500)
          : server.answer(request),
    );

    expect(server.submitted, [ids.last]);
    expect(find.text('EQ-000001'), findsOneWidget);
    expect(find.textContaining('The server did not answer'), findsOneWidget);
  });

  group('evidence', () {
    /// An inspection with two photos and a signature, finished offline.
    Future<(PhoneDatabase, String)> photographed(FakeCatalog server) async {
      final (database, _) = await finishedOffline(server, equipment: []);
      final store = InspectionStore(database, FakeDeviceKey());
      final id = await store.start('e4', 't1', now);
      await store.saveAnswer(answer(id, 'c2-v1-0', value: failValue));
      await store.addPhoto(id, 'c2-v1-0', photo, now);
      await store.addPhoto(id, 'c2-v1-0', photo, now);
      await store.sign(id, 'Rosa Demo', signature, now);
      await store.finish(id, now);
      return (database, id);
    }

    Future<int> contents(PhoneDatabase database) async =>
        (await database.select(database.evidenceContents).get()).length;

    bool isFile(http.Request request) => request.url.path.contains('/files/');

    testWidgets('leaves the phone when the receipt arrives', (tester) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      await openPhone(tester, server: server.answer, database: database);

      expect(server.submitted, [id]);
      expect(server.files.values, unorderedEquals([photo, photo, signature]));
      expect(await contents(database), 0);
      final sent = server.requests.firstWhere(
        (request) => request.url.path.endsWith('/inspections/$id'),
      );
      expect(
        base64Decode(sent.headers['X-Signature']!),
        FakeDeviceKey.seal(utf8.encode('t1-1'), sent.bodyBytes),
      );
    });

    testWidgets('continues from the photo where the connection was lost', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      var lost = false;
      await openPhone(
        tester,
        database: database,
        server: (request) {
          if (isFile(request) && server.files.length == 1 && !lost) {
            lost = true;
            throw http.ClientException('lost');
          }
          return server.answer(request);
        },
      );
      expect(server.submitted, isEmpty);
      expect(await contents(database), 3);

      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(server.submitted, [id]);
      expect(server.requests.where(isFile), hasLength(3));
    });

    testWidgets('waits longer for a photo than for an answer', (tester) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      await openPhone(
        tester,
        database: database,
        server: (request) async {
          if (isFile(request)) {
            await Future<void>.delayed(const Duration(seconds: 40));
          }
          return server.answer(request);
        },
      );
      await tester.pump(const Duration(seconds: 121));
      await tester.pumpAndSettle();
      expect(server.submitted, [id]);
    });

    testWidgets('stays when the receipt is of another document', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      await openPhone(
        tester,
        database: database,
        server: (request) {
          final answer = server.answer(request);
          return request.url.path.endsWith('/complete')
              ? http.Response(
                  jsonEncode({
                    'id': id,
                    'missingFiles': <String>[],
                    'receipt': FakeCatalog.receipt(id, const [1]),
                  }),
                  200,
                )
              : answer;
        },
      );
      expect(await deliveriesOf(database), {Delivery.waiting});
      expect(await contents(database), 3);
    });

    testWidgets('asks once in each round when its phone is blocked', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, ids) = await finishedOffline(
        server,
        equipment: ['e4', 'e7', 'e10'],
      );
      var asked = 0;
      await openPhone(
        tester,
        database: database,
        server: (request) {
          if (request.method != 'PUT') return server.answer(request);
          asked++;
          return refusal(403, 'device_revoked');
        },
      );
      expect(ids, hasLength(3));
      expect(asked, 1);
      expect(await deliveriesOf(database), {Delivery.waiting});
    });

    testWidgets('waits when too many phones were registered today', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, _) = await photographed(server);
      await openPhone(
        tester,
        database: database,
        server: (request) => switch (request.method) {
          'PUT' => refusal(409, 'device_unknown'),
          'POST' => refusal(429, 'too_many_devices'),
          _ => server.answer(request),
        },
      );
      expect(await deliveriesOf(database), {Delivery.waiting});
    });

    testWidgets('of a blocked phone waits, and the list still updates', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      var blocked = true;
      await openPhone(
        tester,
        database: database,
        server: (request) => blocked && request.method == 'PUT'
            ? refusal(403, 'device_revoked')
            : server.answer(request),
      );
      expect(find.text('Hello, Ana Demo'), findsOneWidget);
      expect(
        find.textContaining('This phone is not accepted. Updated'),
        findsOneWidget,
      );
      expect(await deliveriesOf(database), {Delivery.waiting});

      blocked = false;
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(server.submitted, [id]);
    });

    testWidgets('that does not pass holds neither the others nor the list', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      final store = InspectionStore(database, FakeDeviceKey());
      final light = await store.start('e7', 't1', now);
      await store.saveAnswer(answer(light, 'c2-v1-0', value: passValue));
      await store.explainAbsence(light, 'Closed');
      await store.finish(light, now.add(const Duration(minutes: 5)));
      await openPhone(
        tester,
        database: database,
        server: (request) => isFile(request)
            ? throw http.ClientException('reset')
            : server.answer(request),
      );

      expect(server.submitted, [light]);
      expect(server.documents.keys, contains(id));
      expect(server.requests.last.url.path, endsWith('/sync'));
      expect(find.textContaining('The server did not answer'), findsOneWidget);
    });

    testWidgets('of an old key does not hold the current one', (tester) async {
      final server = technicianServer();
      final (database, ids) = await finishedOffline(
        server,
        equipment: ['e4', 'e7', 'e10'],
      );
      await database.customStatement(
        "UPDATE inspections SET device_key = X'01' WHERE id = ?",
        [ids[0]],
      );
      await openPhone(
        tester,
        database: database,
        server: (request) => switch (request.url.path) {
          final path when path.contains(ids[0]) => refusal(
            403,
            'device_revoked',
          ),
          final path when path.contains(ids[1]) => http.Response('', 500),
          _ => server.answer(request),
        },
      );

      expect(server.submitted, [ids[2]]);
      expect(find.textContaining('This phone is not accepted'), findsOneWidget);
    });

    testWidgets('is sent to a server that was created again', (tester) async {
      final server = technicianServer();
      final (database, id) = await photographed(server);
      var recreated = false;
      await openPhone(
        tester,
        database: database,
        server: (request) {
          if (request.url.path.endsWith('/complete') && !recreated) {
            recreated = true;
            server
              ..documents.clear()
              ..devices.clear()
              ..files.clear();
            return refusal(404, 'not_found');
          }
          return server.answer(request);
        },
      );
      expect(await deliveriesOf(database), {Delivery.waiting});
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(server.submitted, [id]);
      expect(server.files, hasLength(3));
    });
  });

  testWidgets('an inspection finished during the sending is also sent', (
    tester,
  ) async {
    final server = technicianServer();
    final gate = Completer<void>();
    var held = false;
    final database = await openPhone(
      tester,
      server: (request) async {
        if (held && request.url.path.endsWith('/sync')) await gate.future;
        return server.answer(request);
      },
    );
    held = true;
    final store = InspectionStore(database, FakeDeviceKey());
    await tester.fling(find.text('EQ-000001'), const Offset(0, 400), 1000);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    final id = await store.start('e4', 't1', now);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
    await store.explainAbsence(id, 'Site is closed');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('EQ-000004'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Finish and seal'));
    await tester.pump(const Duration(seconds: 1));
    expect(server.submitted, isEmpty);

    gate.complete();
    await tester.pumpAndSettle();
    expect(server.submitted, [id]);
    expect(find.textContaining('Your supervisor can see it'), findsOneWidget);
  });

  testWidgets('signing out stops the sending of that person', (tester) async {
    final server = technicianServer();
    final (database, _) = await finishedOffline(
      server,
      equipment: ['e4', 'e7'],
    );
    final gate = Completer<void>();
    await openPhone(
      tester,
      database: database,
      server: (request) async {
        await gate.future;
        return refusal(401, 'invalid_token');
      },
    ).timeout(const Duration(seconds: 1), onTimeout: () => database);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(SettlingDialog.length);
    await tester.tap(find.text('Sign out'));
    await tester.pump(const Duration(seconds: 1));

    gate.complete();
    await tester.pumpAndSettle();
    expect(
      find.text(SessionProblem.expired.message(AppKind.technician)),
      findsNothing,
    );
    expect(await deliveriesOf(database), {Delivery.waiting});
  });

  group('with the application away', () {
    testWidgets('finished work is left to Android until it is sent', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, ids) = await finishedOffline(server);
      final background = FakeBackgroundSending();
      var online = false;
      await openPhone(
        tester,
        database: database,
        background: background,
        server: (request) => online
            ? server.answer(request)
            : throw http.ClientException('offline'),
      );
      expect(background.scheduled, 1);
      expect(await background.ask(), isFalse);

      online = true;
      expect(await background.ask(), isTrue);
      expect(server.submitted, ids);
    });

    testWidgets('nothing is left to Android without finished work', (
      tester,
    ) async {
      final background = FakeBackgroundSending();
      await openPhone(tester, background: background);
      expect(background.scheduled, 0);
      expect(await background.ask(), isTrue);
    });

    testWidgets('the application does not keep trying by itself', (
      tester,
    ) async {
      final server = technicianServer();
      final (database, _) = await finishedOffline(server);
      final background = FakeBackgroundSending();
      var requests = 0;
      await openPhone(
        tester,
        database: database,
        background: background,
        server: (_) {
          requests++;
          throw http.ClientException('offline');
        },
      );
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await background.ask();
      final before = requests;
      await tester.pump(const Duration(minutes: 10));
      expect(requests, before);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(requests, greaterThan(before));
    });
  });

  group('without a screen', () {
    ProviderContainer unattended(
      PhoneDatabase database,
      Answering server, {
      bool signedIn = true,
    }) {
      final container = ProviderContainer(
        overrides: [
          appKindProvider.overrideWithValue(AppKind.technician),
          signInServiceProvider.overrideWithValue(
            FakeSignInService(signedIn: signedIn),
          ),
          ...phoneOverrides,
          sessionProvider.overrideWith(UnattendedSession.new),
          phoneDatabaseProvider.overrideWithValue(database),
          deviceKeyProvider.overrideWithValue(FakeDeviceKey()),
          backgroundSendingProvider.overrideWithValue(FakeBackgroundSending()),
          clockProvider.overrideWithValue(() => now),
          apiClientProvider.overrideWithValue(
            ApiClient(
              baseUrl: Uri.parse('http://api.test'),
              client: MockClient((request) async => server(request)),
              token: ({bool refresh = false}) async => 'token',
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    testWidgets('everything is sent', (tester) async {
      final server = technicianServer();
      final (database, ids) = await finishedOffline(
        server,
        equipment: ['e4', 'e7'],
      );
      expect(await sendEverything(unattended(database, server.answer)), isTrue);
      expect(server.submitted, ids);
      expect(await deliveriesOf(database), {Delivery.sent});
    });

    testWidgets('it asks for another time when the network fails', (
      tester,
    ) async {
      final (database, _) = await finishedOffline(technicianServer());
      final container = unattended(
        database,
        (_) => throw http.ClientException('offline'),
      );
      expect(await sendEverything(container), isFalse);
      expect(await deliveriesOf(database), {Delivery.waiting});
    });

    testWidgets('a lost access keeps the work and the person', (tester) async {
      final (database, _) = await finishedOffline(technicianServer());
      final container = unattended(
        database,
        (_) => refusal(403, 'user_inactive'),
      );
      expect(await sendEverything(container), isTrue);
      expect(await deliveriesOf(database), {Delivery.waiting});
      expect(await PhoneProfileStore(database).read(), isNotNull);
    });

    testWidgets('nobody signed in means nothing to do', (tester) async {
      final server = technicianServer();
      final (database, _) = await finishedOffline(server);
      final container = unattended(database, server.answer, signedIn: false);
      expect(await sendEverything(container), isTrue);
      expect(server.submitted, isEmpty);
    });
  });

  testWidgets('the list is not downloaded again without changes', (
    tester,
  ) async {
    final server = technicianServer();
    final answers = <int>[];
    await openPhone(
      tester,
      server: (request) {
        final answer = server.answer(request);
        if (request.url.path.endsWith('/sync')) answers.add(answer.statusCode);
        return answer;
      },
    );
    await tester.pump(const Duration(minutes: 6));
    await tester.pumpAndSettle();
    expect(answers, [200, 304]);
    expect(find.text('EQ-000001'), findsOneWidget);
  });

  testWidgets('a server that was created again asks to sign in', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, _) = await finishedOffline(server);
    await openPhone(tester, server: server.answer, database: database);
    await tester.pumpWidget(const SizedBox());

    await openPhone(
      tester,
      database: database,
      server: (_) => http.Response(
        '{"technicianId":"new","sites":[],"equipment":[],"checklists":[],'
        '"assignments":[]}',
        200,
      ),
    );
    expect(
      find.text(SessionProblem.expired.message(AppKind.technician)),
      findsOneWidget,
    );
  });

  testWidgets('sent inspections leave the phone after a week', (tester) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(server);
    await DeliveryStore(database).markSent(
      ids.single,
      now.subtract(const Duration(days: 8)),
      receiptFor(ids.single, const []),
    );
    await openPhone(tester, server: server.answer, database: database);

    expect(await kept(database), isEmpty);
    expect(find.text(sentTitle), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets('every state is readable in the ${brightness.name} theme', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final server = technicianServer();
      final (database, ids) = await finishedOffline(
        server,
        equipment: ['e4', 'e7', 'e10'],
      );
      final deliveries = DeliveryStore(database);
      await deliveries.markSent(ids[0], now, receiptFor(ids[0], const []));
      await deliveries.markRefused(ids[1], 'The checklist is another one.');
      await openPhone(
        tester,
        database: database,
        size: const Size(800, 2600),
        server: (_) => throw http.ClientException('offline'),
      );
      await expectReadable(tester, 'home');

      for (final code in ['EQ-000004', 'EQ-000007', 'EQ-000010']) {
        await tester.tap(find.text(code).last);
        await tester.pumpAndSettle();
        await expectReadable(tester, 'review of $code');
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('EQ-000001'));
      await tester.pumpAndSettle();
      await expectReadable(tester, 'equipment');
      await tester.tap(find.text('Start inspection'));
      await tester.pumpAndSettle();
      await expectReadable(tester, 'question');
    });
  }

  for (final brightness in Brightness.values) {
    testWidgets('text stays readable while it scrolls in the '
        '${brightness.name} theme', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final (database, ids) = await finishedOffline(
        technicianServer(),
        equipment: ['e4', 'e7', 'e10'],
      );
      final deliveries = DeliveryStore(database);
      await deliveries.markSent(ids[0], now, receiptFor(ids[0], const []));
      await deliveries.markRefused(ids[1], 'The checklist is another one.');
      await openPhone(
        tester,
        database: database,
        size: const Size(390, 700),
        server: (_) => throw http.ClientException('offline'),
      );
      await expectReadableWhileScrolling(tester, 'home');

      await tester.dragUntilVisible(
        find.text('EQ-000007').hitTestable(),
        find.byType(Scrollable).first,
        const Offset(0, 100),
      );
      await tester.tap(find.text('EQ-000007'));
      await tester.pumpAndSettle();
      await expectReadableWhileScrolling(tester, 'review');
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.dragUntilVisible(
        find.text('EQ-000001').hitTestable(),
        find.byType(Scrollable).first,
        const Offset(0, 100),
      );
      await tester.tap(find.text('EQ-000001'));
      await tester.pumpAndSettle();
      await expectReadableWhileScrolling(tester, 'equipment');
    });
  }

  testWidgets('sent inspections start at the same margin', (tester) async {
    final (database, ids) = await finishedOffline(
      technicianServer(),
      equipment: ['e4', 'e7', 'e10'],
    );
    final deliveries = DeliveryStore(database);
    for (final id in ids) {
      await deliveries.markSent(id, now, receiptFor(id, const []));
    }
    await openPhone(
      tester,
      database: database,
      size: const Size(390, 2600),
      server: (_) => throw http.ClientException('offline'),
    );

    for (final code in ['EQ-000004', 'EQ-000007', 'EQ-000010']) {
      expect(tester.getTopLeft(find.text(code)).dx, 36, reason: code);
    }
  });

  testWidgets('every sending state fits a small phone with large text', (
    tester,
  ) async {
    final server = technicianServer();
    final (database, ids) = await finishedOffline(
      server,
      equipment: ['e4', 'e7', 'e10'],
    );
    final deliveries = DeliveryStore(database);
    await deliveries.markSent(ids[0], now, receiptFor(ids[0], const []));
    await deliveries.markRefused(ids[1], 'A long reason. ' * 8);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openPhone(
      tester,
      database: database,
      size: const Size(320, 568),
      server: (_) => throw http.ClientException('offline'),
    );

    for (final title in [
      'Not accepted by the server',
      waitingTitle,
      sentTitle,
    ]) {
      await tester.scrollUntilVisible(find.text(title), 150);
      expect(tester.takeException(), isNull);
    }
    await tester.scrollUntilVisible(find.textContaining('Sent today at'), 100);
    await tester.ensureVisible(find.textContaining('Sent today at'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Sent today at'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your supervisor can see it'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
