import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/design/broken_view.dart';
import 'package:inspecttrail/src/design/motion.dart';
import 'package:inspecttrail/src/design/tag.dart';
import 'package:inspecttrail/src/panel/panel_routes.dart';
import 'package:inspecttrail/src/design/photo_print.dart';
import 'package:inspecttrail/src/panel/received.dart' show Flag;
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:material_ui/material_ui.dart';

import 'contrast.dart';
import 'fake_catalog.dart';
import 'fakes.dart';

final _mouse = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
  Future<FakeCatalog> openPanel(
    WidgetTester tester, {
    FakeCatalog? catalog,
    Size size = const Size(1360, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = catalog ?? FakeCatalog();
    await openApp(
      tester,
      signIn: FakeSignInService(signedIn: true),
      server: server.answer,
      kind: AppKind.panel,
      home: panelRoute,
    );
    return server;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> drag(WidgetTester tester, String code, Offset target) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.text(code)),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  Offset cell(WidgetTester tester, String technician, String column) => Offset(
    tester.getTopLeft(find.text(column)).dx + 60,
    tester.getCenter(find.text(technician)).dy + 60,
  );

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  group('board', () {
    testWidgets('a dropped tag changes technician and day, and can go back', (
      tester,
    ) async {
      final server = await openPanel(tester);

      await drag(tester, 'EQ-000002', cell(tester, 'Bruno Demo', 'Fri'));

      expect(server.changes.single.method, 'PATCH');
      expect(jsonDecode(server.changes.single.body), {
        'technicianId': 't2',
        'dueOn': '2026-12-25',
      });
      expect(
        find.text('EQ-000002 is with Bruno Demo. Due Fri, 25 Dec.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(jsonDecode(server.changes.last.body), {
        'technicianId': 't1',
        'dueOn': '2026-12-22',
      });
    }, variant: _mouse);

    testWidgets('the keyboard shows which tag it opens', (tester) async {
      await openPanel(tester);
      final tag = find.ancestor(
        of: find.text('EQ-000001'),
        matching: find.byType(TagCard),
      );
      BorderSide? outline() =>
          (tester
                      .widget<Material>(
                        find
                            .descendant(
                              of: tag,
                              matching: find.byType(Material),
                            )
                            .first,
                      )
                      .shape!
                  as TagBorder)
              .side;
      expect(outline(), isNull);

      for (var i = 0; i < 12 && outline() == null; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(outline(), isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Inspection of EQ-000001'), findsOneWidget);
    });

    testWidgets('an overdue tag changes technician without a new date', (
      tester,
    ) async {
      final server = await openPanel(tester);

      await drag(tester, 'EQ-000001', cell(tester, 'Davi Demo', 'Overdue'));

      expect(jsonDecode(server.changes.single.body), {'technicianId': 't3'});
    }, variant: _mouse);

    testWidgets('a day in the past takes no tag', (tester) async {
      final server = await openPanel(tester);

      await drag(tester, 'EQ-000003', cell(tester, 'Ana Demo', 'Overdue'));

      expect(server.changes, isEmpty);
    }, variant: _mouse);

    testWidgets('a refused move returns the tag and says why', (tester) async {
      final server = await openPanel(tester);
      final before = tester.getCenter(find.text('EQ-000002'));
      server.nextChange = refusal(409, 'assignment_closed');

      await drag(tester, 'EQ-000002', cell(tester, 'Bruno Demo', 'Fri'));

      expect(find.text('Refused: assignment_closed.'), findsOneWidget);
      expect(tester.getCenter(find.text('EQ-000002')), before);
    }, variant: _mouse);

    testWidgets('a tag leaves the tray to a technician and comes back', (
      tester,
    ) async {
      final server = await openPanel(tester);

      await drag(tester, 'EQ-000005', cell(tester, 'Davi Demo', 'Today'));
      expect(jsonDecode(server.changes.single.body), {
        'equipmentId': 'e5',
        'technicianId': 't3',
        'dueOn': '2026-12-22',
      });

      await drag(
        tester,
        'EQ-000005',
        tester.getCenter(find.text('Not assigned')),
      );
      expect(server.changes.last.url.path, endsWith('/cancel'));
      expect(find.text('Inspection of EQ-000005 cancelled.'), findsOneWidget);
    }, variant: _mouse);

    testWidgets('everything also works without dragging', (tester) async {
      final server = await openPanel(tester);

      await tap(tester, find.text('EQ-000009'));
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Assign'))
            .onPressed,
        isNull,
      );
      await tap(tester, find.text('Technician'));
      await tap(tester, find.text('Bruno Demo').last);
      await tap(tester, find.widgetWithText(FilledButton, 'Assign'));

      expect(jsonDecode(server.changes.single.body), {
        'equipmentId': 'e9',
        'technicianId': 't2',
        'dueOn': '2026-12-22',
      });
      expect(find.text('EQ-000009 assigned to Bruno Demo.'), findsOneWidget);
    }, variant: _mouse);

    testWidgets('a long press moves a tag on a touch screen', (tester) async {
      final server = await openPanel(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('EQ-000002')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(cell(tester, 'Ana Demo', 'Wed'));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(jsonDecode(server.changes.single.body), {'dueOn': '2026-12-23'});
    });
  });

  group('equipment', () {
    testWidgets('search finds by code, name and site', (tester) async {
      await openPanel(tester);
      await tap(tester, find.text('Equipment'));

      await tester.enterText(find.byType(TextField), 'clinic hoist');
      await tester.pumpAndSettle();
      expect(find.text('EQ-000009'), findsOneWidget);
      expect(find.text('EQ-000003'), findsNothing);

      await tester.enterText(find.byType(TextField), 'nothing like this');
      await tester.pumpAndSettle();
      expect(
        find.text('No equipment matches “nothing like this”.'),
        findsOneWidget,
      );
    });

    testWidgets('a new equipment hangs on its site', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('New equipment'));

      await tap(tester, find.text('Create equipment'));
      expect(find.text('Choose the site.'), findsOneWidget);
      expect(server.changes, isEmpty);

      await tester.enterText(field('Name'), 'Sprinkler valve');
      await tap(tester, find.text('Site'));
      await tap(tester, find.text('Northside Clinic').last);
      await tap(tester, find.text('Checklist'));
      await tap(tester, find.text('Lifting hoist').last);
      await tap(tester, find.text('Create equipment'));

      expect(jsonDecode(server.changes.single.body), {
        'name': 'Sprinkler valve',
        'siteId': 's2',
        'checklistId': 'c3',
      });
      expect(find.text('EQ-000014'), findsOneWidget);
    });

    testWidgets('a refused form stays open with the typed text', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('New site'));
      await tester.enterText(field('Name'), 'Dock');
      await tester.enterText(field('Address'), '1 Quay Street');
      server.nextChange = http.Response(
        jsonEncode({
          'code': 'validation_failed',
          'detail': 'Some fields are invalid.',
          'errors': {
            'name': ['Use at most 100 characters.'],
          },
        }),
        422,
      );

      await tap(tester, find.text('Create site'));

      expect(find.text('Use at most 100 characters.'), findsOneWidget);
      expect(find.text('Dock'), findsOneWidget);
    });

    testWidgets('details show the label and deactivate the equipment', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('EQ-000005'));

      expect(find.bySemanticsLabel('Label of EQ-000005'), findsOneWidget);
      await tap(tester, find.text('Deactivate'));

      expect(jsonDecode(server.changes.single.body), {'active': false});
      expect(find.text('Inactive. It cannot be assigned.'), findsOneWidget);
    });
  });

  group('checklists', () {
    testWidgets('a new version is published and the first one stays', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Checklists'));
      await tap(tester, find.text('Edit into version 2'));

      await tester.enterText(field('What to check').first, 'Path is clear');
      await tap(tester, find.byTooltip('Remove item 4'));
      await tap(tester, find.widgetWithText(FilledButton, 'Publish version 2'));
      await tap(
        tester,
        find.widgetWithText(FilledButton, 'Publish version 2').last,
      );

      expect(server.changes.map((request) => request.method), ['PUT', 'POST']);
      expect(find.text('Published 22 Dec 2026'), findsOneWidget);
      expect(find.text('Path is clear'), findsOneWidget);
      expect(find.text('Serial number on the cylinder'), findsNothing);

      await tap(tester, find.text('Version 1').last);
      expect(
        find.text('Nothing blocks access to the extinguisher'),
        findsOneWidget,
      );
      expect(find.text('Serial number on the cylinder'), findsOneWidget);
    });

    testWidgets('limits are checked before saving', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Checklists'));
      await tap(tester, find.text('Edit into version 2'));

      await tester.enterText(field('Minimum'), '20');
      await tap(tester, find.text('Save draft'));
      expect(find.text('Lower than the minimum.'), findsOneWidget);
      expect(server.changes, isEmpty);

      await tester.enterText(field('Minimum'), '9,5');
      await tap(tester, find.text('Save draft'));
      final body = jsonDecode(server.changes.single.body) as Json;
      expect((body['items']! as List)[1], containsPair('minimum', 9.5));
      expect(find.text('Draft saved.'), findsOneWidget);
    });

    testWidgets('unsaved changes are not lost by accident', (tester) async {
      await openPanel(tester);
      await tap(tester, find.text('Checklists'));
      await tap(tester, find.text('Edit into version 2'));
      await tester.enterText(field('What to check').first, 'Unsaved text');

      await tap(tester, find.text('Lifting hoist'));
      await tap(tester, find.text('Keep editing'));
      expect(find.text('Unsaved text'), findsOneWidget);

      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('Checklists'));
      expect(find.text('Unsaved text'), findsOneWidget);

      await tap(tester, find.text('Lifting hoist'));
      await tap(tester, find.text('Discard changes'));
      expect(find.text('Emergency stop works'), findsOneWidget);
    });

    testWidgets('an empty panel leads to the first checklist', (tester) async {
      await openPanel(tester, catalog: FakeCatalog.empty());
      expect(find.text('No equipment registered yet.'), findsOneWidget);
      await tap(tester, find.text('Checklists'));
      await tap(tester, find.text('New checklist'));
      await tester.enterText(field('Name'), 'Ladder');
      await tap(tester, find.text('Create checklist'));

      expect(find.text('Draft of version 1'), findsOneWidget);
      await tap(tester, find.text('Add item'));
      expect(field('What to check'), findsOneWidget);
    });
  });

  group('a record that no longer exists', () {
    void remove(FakeCatalog server, String equipmentId) {
      server.assignments.removeWhere(
        (item) => item['equipmentId'] == equipmentId,
      );
      server.equipment.removeWhere((item) => item['id'] == equipmentId);
    }

    testWidgets('closes the inspection dialog with a way out', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('EQ-000002'));
      remove(server, 'e2');
      server.nextChange = refusal(404, 'not_found');

      await tap(tester, find.text('Cancel inspection'));

      expect(tester.takeException(), isNull);
      expect(find.text('EQ-000002 is no longer registered'), findsOneWidget);
      await tap(tester, find.text('Back to the panel'));
      expect(find.text('EQ-000002 is no longer registered'), findsNothing);
      expect(find.text('EQ-000001'), findsOneWidget);
    }, variant: _mouse);

    for (final (name, size) in const [
      ('a wide panel', Size(1360, 900)),
      ('a narrow panel', Size(677, 769)),
    ]) {
      testWidgets('closes its details on $name', (tester) async {
        final server = await openPanel(tester, size: size);
        await tap(tester, find.text('Equipment').first);
        await tap(tester, find.text('EQ-000005'));
        remove(server, 'e5');
        server.nextChange = refusal(404, 'not_found');

        await tap(tester, find.text('Deactivate'));

        expect(tester.takeException(), isNull);
        expect(find.text('Deactivate'), findsNothing);
        await tap(tester, find.text('Back to the panel'));
        expect(find.text('Back to the panel'), findsNothing);
      });
    }

    testWidgets('does not break lists read at different moments', (
      tester,
    ) async {
      final server = FakeCatalog();
      server.equipment.removeWhere((item) => item['id'] == 'e2');
      server.sites.removeWhere((item) => item['id'] == 's3');
      await openPanel(tester, catalog: server);

      expect(tester.takeException(), isNull);
      expect(find.text('EQ-000001'), findsOneWidget);
      expect(find.text('EQ-000002'), findsNothing);
      expect(find.text('EQ-000011'), findsNothing);
    });

    testWidgets('never leaves a grey screen without a way out', (tester) async {
      final standard = ErrorWidget.builder;
      BrokenView.install();
      await openPanel(tester);
      final context = tester.element(find.text('Next seven days'));
      showHangingDialog<void>(
        context: context,
        builder: (_) => Builder(builder: (_) => throw StateError('broken')),
      ).ignore();
      await tester.pumpAndSettle();
      ErrorWidget.builder = standard;

      expect(tester.takeException(), isStateError);
      expect(find.text('This part could not be shown'), findsOneWidget);
      await tap(tester, find.text('Close'));
      expect(find.text('This part could not be shown'), findsNothing);
    });
  });

  group('received', () {
    testWidgets('an arrival is announced and shown without reloading', (
      tester,
    ) async {
      final server = FakeCatalog()..receive(1);
      await openPanel(tester, catalog: server);
      expect(find.text('Received'), findsOneWidget);

      server
        ..receive(3, failed: true, flags: ['reassigned'])
        ..assignments.removeWhere((item) => item['equipmentId'] == 'e3');
      expect(find.text('EQ-000003'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Received, 1 new'), findsOneWidget);
      final waiting = server.assignments.length;
      expect(waiting, 8);

      await tap(tester, find.text('Received, 1 new'));
      expect(find.text('Received, 1 new'), findsNothing);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Was moved'), findsOneWidget);
      expect(find.text('EQ-000003'), findsOneWidget);

      server.receive(2);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('EQ-000002'), findsOneWidget);
    });

    testWidgets('details explain the reading, the notes and the flags', (
      tester,
    ) async {
      final server = FakeCatalog()
        ..receive(1, failed: true, flags: ['phone_clock_ahead', 'from_future']);
      await openPanel(tester, catalog: server);
      await tap(tester, find.text('Received'));
      await tap(tester, find.text('EQ-000001'));

      expect(find.text('9.2 bar'), findsOneWidget);
      expect(find.text('Accepted from 10 to 14.5 bar'), findsOneWidget);
      expect(find.text('Gauge moves slowly'), findsOneWidget);
      expect(find.text('Not applicable'), findsOneWidget);
      expect(find.textContaining('after 9 minutes'), findsOneWidget);
      expect(find.textContaining('times are not reliable'), findsOneWidget);
      expect(find.text('Needs attention'), findsOneWidget);
      await tap(tester, find.byTooltip('Close details'));
      expect(find.text('9.2 bar'), findsNothing);
    });

    Future<FakeCatalog> openDetails(
      WidgetTester tester,
      FakeCatalog server,
    ) async {
      server.receive(1, failed: true);
      await openPanel(tester, catalog: server);
      await tap(tester, find.text('Received'));
      await tap(tester, find.text('EQ-000001'));
      return server;
    }

    int requestsFor(FakeCatalog server, String path) => server.requests
        .where((request) => request.url.path.endsWith(path))
        .length;

    testWidgets('evidence shows the photos, who signed and the seal', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog());

      expect(find.text('No. 000012'), findsOneWidget);
      expect(find.text('The seal is whole'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Photo \d$')), findsNWidgets(2));
      expect(find.text('Rosa Demo'), findsOneWidget);
      expect(find.bySemanticsLabel('Signature'), findsOneWidget);

      await tap(tester, find.bySemanticsLabel('Photo 2'));
      expect(find.text('Remove photo'), findsNothing);
      await tap(tester, find.text('Close'));
      await tap(tester, find.text('Download proof'));
      expect(requestsFor(server, '/inspections/i1/package'), 1);
      expect(find.text('Download proof'), findsOneWidget);
    });

    testWidgets('a broken seal warns and offers no proof', (tester) async {
      await openDetails(
        tester,
        FakeCatalog()
          ..sealProblem = 'document_changed'
          ..signedBy = null,
      );
      expect(find.text('The seal is broken'), findsOneWidget);
      expect(find.textContaining('Do not rely on it'), findsOneWidget);
      expect(find.text('Download proof'), findsNothing);
      expect(find.text('Nobody signed. Site is closed'), findsOneWidget);
    });

    testWidgets('a photo that did not load can be asked again', (tester) async {
      final server = await openDetails(
        tester,
        FakeCatalog()..lostFiles.addAll(['photo-2', 'signature']),
      );
      expect(find.text('Refused: evidence_changed.'), findsOneWidget);
      expect(find.textContaining('Rosa Demo\nRefused'), findsOneWidget);

      server.lostFiles.clear();
      await tap(
        tester,
        find.bySemanticsLabel('Photo 2 did not load. Try again'),
      );
      expect(find.text('Refused: evidence_changed.'), findsNothing);
      await tap(tester, find.text('Try again'));
      expect(find.text('Rosa Demo'), findsOneWidget);
      expect(requestsFor(server, 'files/photo-1'), 1);
    });

    testWidgets('photos leave the panel with the person', (tester) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.byTooltip('Sign out'));
      expect(find.byType(PhotoPrint), findsNothing);

      server.lostFiles.addAll(['photo-1', 'photo-2']);
      await tester.enterText(field('Email'), 'other@demo.test');
      await tester.enterText(field('Password'), password);
      await tap(tester, find.text('Sign in'));
      await tap(tester, find.text('Received'));
      await tap(tester, find.text('EQ-000001'));
      expect(find.text('Refused: evidence_changed.'), findsOneWidget);
    });

    testWidgets('a lost phone is blocked and accepted again', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Received'));
      await tap(tester, find.text('Phones'));
      expect(find.text('Google Pixel 7'), findsOneWidget);
      expect(find.textContaining('Registered 20 Dec'), findsOneWidget);

      await tap(tester, find.text('Block').first);
      await tap(tester, find.text('Keep it'));
      expect(server.changes, isEmpty);
      await tap(tester, find.text('Block').first);
      await tap(tester, find.text('Block phone'));
      expect(find.text('Blocked'), findsOneWidget);
      await tap(tester, find.text('Accept again'));
      expect(find.text('Blocked'), findsNothing);
      expect(server.changes.map((request) => request.url.path), [
        '/api/v1/devices/d1/revoke',
        '/api/v1/devices/d1/restore',
      ]);

      server.nextChange = refusal(500, 'broken');
      await tap(tester, find.text('Block').first);
      await tap(tester, find.text('Block phone'));
      expect(find.text('Blocked'), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('older inspections load after the first fifty', (tester) async {
      final server = FakeCatalog();
      for (var i = 1; i <= 70; i++) {
        server.receive(i, at: today.subtract(Duration(hours: 70 - i)));
      }
      await openPanel(tester, catalog: server);
      await tap(tester, find.text('Received'));
      final more = find.text('Show older inspections');
      await tester.scrollUntilVisible(
        more,
        600,
        maxScrolls: 200,
        scrollable: find.byType(Scrollable).last,
      );
      server.receive(71);
      await tap(tester, more);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      expect(more, findsNothing);
      final shown = <Object?>{};
      for (final direction in [600.0, -600.0]) {
        for (var i = 0; i < 40; i++) {
          shown.addAll(
            tester
                .widgetList<SizedBox>(find.byType(SizedBox))
                .map((box) => box.key)
                .whereType<ValueKey<String>>()
                .map((key) => key.value)
                .where((id) => RegExp(r'^i\d+$').hasMatch(id)),
          );
          await tester.drag(find.byType(ListView).last, Offset(0, -direction));
          await tester.pumpAndSettle();
        }
      }
      expect(shown, hasLength(71));
    });

    testWidgets('a lost connection keeps the list and says so', (tester) async {
      final server = FakeCatalog()..receive(1);
      var online = true;
      tester.view.physicalSize = const Size(1360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openApp(
        tester,
        signIn: FakeSignInService(signedIn: true),
        server: (request) => online
            ? server.answer(request)
            : throw http.ClientException('offline'),
        kind: AppKind.panel,
        home: panelRoute,
      );
      await tap(tester, find.text('Received'));
      online = false;
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Not updated. Trying again'), findsOneWidget);
      expect(find.text('EQ-000001'), findsOneWidget);

      online = true;
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Updates by itself'), findsOneWidget);
    });
  });

  testWidgets('a supervisor deactivated during the work leaves the panel', (
    tester,
  ) async {
    final server = await openPanel(tester);
    server.nextChange = refusal(403, 'user_inactive');

    await drag(tester, 'EQ-000002', cell(tester, 'Bruno Demo', 'Fri'));

    expect(
      find.text(SessionProblem.inactive.message(AppKind.panel)),
      findsWidgets,
    );
    expect(field('Email'), findsOneWidget);
  }, variant: _mouse);

  testWidgets('a phone shows every section and two tags side by side', (
    tester,
  ) async {
    final server = FakeCatalog()
      ..receive(1)
      ..receive(2);
    const screen = Size(360, 740);
    await openPanel(tester, catalog: server, size: screen);
    server.receive(3);
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    for (final label in ['Board', 'Received, 1 new', 'Equipment']) {
      final tag = tester.getRect(find.text(label));
      expect(tag.left >= 0 && tag.right <= screen.width, isTrue, reason: label);
    }
    expect(
      tester.getRect(find.text('Checklists')).right,
      lessThanOrEqualTo(screen.width),
    );

    await tap(tester, find.text('Received, 1 new'));
    expect(
      tester.getTopLeft(find.text('EQ-000003')).dy,
      tester.getTopLeft(find.text('EQ-000002')).dy,
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('every text is readable in the ${brightness.name} theme', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final server = FakeCatalog()
        ..receive(1)
        ..receive(2, failed: true, flags: ['duplicate_assignment']);
      await openPanel(tester, catalog: server);
      await expectReadable(tester, 'board');

      await tap(tester, find.text('Received'));
      await expectReadable(tester, 'received');
      await tap(tester, find.text('EQ-000002'));
      await expectReadable(tester, 'received details');
      await tap(tester, find.text('Phones'));
      await expectReadable(tester, 'phones');
      await tap(tester, find.byTooltip('Close phones'));
      for (final section in ['Equipment', 'Checklists']) {
        await tap(tester, find.text(section).first);
        await expectReadable(tester, section);
      }
    });
  }

  for (final (name, size, scale) in const [
    ('a phone', Size(390, 780), 1.0),
    ('a tablet', Size(820, 1180), 1.0),
    ('large text', Size(1280, 900), 2.0),
    ('large text on a phone', Size(390, 780), 2.0),
  ]) {
    testWidgets('every section fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final server = FakeCatalog();
      for (var i = 1; i <= 12; i++) {
        server.receive(
          i,
          failed: i.isEven,
          technician: 'Maria Aparecida dos Santos Albuquerque',
          name: 'Emergency lighting distribution panel, underground garage B2',
          flags: i == 12
              ? [
                  for (final flag in Flag.values)
                    if (flag != Flag.other) flag.code,
                ]
              : const [],
        );
      }
      await openPanel(tester, catalog: server, size: size);
      expect(tester.takeException(), isNull);

      await tap(tester, find.text('Received'));
      expect(tester.takeException(), isNull, reason: 'received');
      await tap(tester, find.text('Phones'));
      await tap(tester, find.text('Block').first);
      expect(tester.takeException(), isNull, reason: 'phones');
      await tap(tester, find.byTooltip('Close phones'));
      await tap(tester, find.text('EQ-000012'));
      expect(find.text('9.2 bar'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'received details');
      await tap(tester, find.byTooltip('Close details'));

      for (final section in ['Equipment', 'Checklists']) {
        await tap(tester, find.text(section).first);
        expect(tester.takeException(), isNull, reason: section);
      }
      final edit = find.text('Edit into version 2');
      await tester.scrollUntilVisible(
        edit,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tap(tester, edit);
      expect(tester.takeException(), isNull, reason: 'draft');
    });
  }
}
