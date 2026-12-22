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
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:material_ui/material_ui.dart';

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

  for (final (name, size, scale) in const [
    ('a phone', Size(390, 780), 1.0),
    ('a tablet', Size(820, 1180), 1.0),
    ('large text', Size(1280, 900), 2.0),
    ('large text on a phone', Size(390, 780), 2.0),
  ]) {
    testWidgets('every section fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPanel(tester, size: size);
      expect(tester.takeException(), isNull);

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
