import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' show Image, encodePng;
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/design/broken_view.dart';
import 'package:inspecttrail/src/design/motion.dart';
import 'package:inspecttrail/src/design/tag.dart';
import 'package:inspecttrail/src/panel/panel_routes.dart';
import 'package:inspecttrail/src/design/photo_print.dart';
import 'package:inspecttrail/src/design/stamp.dart';
import 'package:inspecttrail/src/panel/received.dart' show Flag;
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:material_ui/material_ui.dart' hide Image;

import 'contrast.dart';
import 'fake_catalog.dart';
import 'fakes.dart';
import 'open_panel.dart';
import 'tap.dart';

final _mouse = TargetPlatformVariant.only(TargetPlatform.windows);

void main() {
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

  final received = find.textContaining('Received').first;

  Finder hung(String id) => find.byWidgetPredicate(
    (widget) => widget is SizedBox && widget.key == ValueKey(id),
  );

  group('board', () {
    testWidgets('work given back to who had finished it says so', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await drag(tester, 'EQ-000002', cell(tester, 'Bruno Demo', 'Fri'));
      server.finishedBy.add('t1');
      await tap(tester, find.text('Undo'));
      expect(
        find.text('The inspection of EQ-000002 had already arrived.'),
        findsOneWidget,
      );
      expect(find.text('EQ-000002'), findsOneWidget);
    }, variant: _mouse);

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

    testWidgets('a board left open follows the day', (tester) async {
      var now = DateTime(2026, 12, 31, 23, 59);
      await openPanel(tester, clock: () => now);
      expect(find.text('31 Dec'), findsOneWidget);
      expect(find.text('1 Jan 2027'), findsOneWidget);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('EQ-000005'));
      await tap(tester, find.text('Assign inspection'));
      expect(find.text('Due today'), findsWidgets);

      now = DateTime(2027, 1, 1, 0, 0, 30);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.text('Bruno Demo').last);
      expect(find.text('Due today'), findsWidgets);
    });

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

    for (final arrived in [false, true]) {
      testWidgets(
        'undo gives the same overdue inspection back, arrived: $arrived',
        (tester) async {
          final server = await openPanel(
            tester,
            clock: () => today.add(const Duration(days: 3)),
          );
          final id = server.assignments.firstWhere(
            (item) => item['equipmentId'] == 'e2',
          )['id'];
          await tap(tester, find.text('EQ-000002'));
          await tap(tester, find.text('Cancel inspection'));
          if (arrived) server.cancelled.single['status'] = 'completed';
          await tap(tester, find.text('Undo'));

          expect(
            server.changes.last.url.path,
            '/api/v1/assignments/$id/reopen',
          );
          expect(
            find.text('The inspection of EQ-000002 had already arrived.'),
            arrived ? findsOneWidget : findsNothing,
          );
          expect(server.assignments.any((item) => item['id'] == id), !arrived);
        },
      );
    }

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
      expect(find.text('Received, 1 to review'), findsOneWidget);

      server
        ..receive(3, failed: true, flags: ['reassigned'])
        ..assignments.removeWhere((item) => item['equipmentId'] == 'e3');
      expect(find.text('EQ-000003'), findsOneWidget);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Received, 2 to review'), findsOneWidget);
      final waiting = server.assignments.length;
      expect(waiting, 8);

      await tap(tester, received);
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
      await tap(tester, received);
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
      FakeCatalog server, {
      http.Response Function(http.Request request)? answer,
    }) async {
      server.receive(1, failed: true);
      await openPanel(tester, catalog: server, answer: answer);
      await tap(tester, received);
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

    testWidgets('every item of the checklist is listed in its order', (
      tester,
    ) async {
      await openDetails(tester, FakeCatalog());

      final prompts = [
        'Pressure',
        'Pin and tamper seal are in place',
        'Anything else to report',
        'Serial number on the cylinder',
      ];
      final places = [
        for (final prompt in prompts) tester.getTopLeft(find.text(prompt)).dy,
      ];
      expect(places, [...places]..sort());
      expect(find.text('Left empty'), findsOneWidget);
    });

    testWidgets('a different copy keeps the seal and the proof', (
      tester,
    ) async {
      await openDetails(tester, FakeCatalog()..sealProblem = 'copy_changed');
      expect(find.text('The seal is whole'), findsOneWidget);
      expect(find.textContaining('Only the copy'), findsOneWidget);
      expect(find.text('Download proof'), findsOneWidget);
    });

    testWidgets('a damaged document still explains itself', (tester) async {
      await openDetails(
        tester,
        FakeCatalog()
          ..documentLost = true
          ..sealProblem = 'document_changed',
      );
      expect(tester.takeException(), isNull);
      expect(find.text('The seal is broken'), findsOneWidget);
      expect(find.textContaining('answers cannot be shown'), findsOneWidget);
    });

    testWidgets('an account that was deactivated explains the wait', (
      tester,
    ) async {
      await openPanel(
        tester,
        catalog: FakeCatalog()..arrive(1, since: today, left: true),
        clock: () => today.add(const Duration(minutes: 5)),
      );
      await tap(tester, received);
      expect(
        find.textContaining('account of Ana Demo was deactivated'),
        findsOneWidget,
      );
      expect(find.text('Stop waiting'), findsOneWidget);
    });

    testWidgets('forty photos and one very tall fit', (tester) async {
      final server = FakeCatalog()..photos = 40;
      final tall = encodePng(Image(width: 60, height: 6000));
      await openDetails(
        tester,
        server,
        answer: (request) => request.url.path.endsWith('files/photo-1')
            ? http.Response.bytes(tall, 200)
            : server.answer(request),
      );
      expect(find.bySemanticsLabel(RegExp(r'^Photo \d+$')), findsNWidgets(40));
      await tap(tester, find.bySemanticsLabel('Photo 1'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Close'));
    });

    testWidgets('an inspection without all its photos is not hidden', (
      tester,
    ) async {
      final server = FakeCatalog()
        ..arrive(1, since: today.add(const Duration(hours: 8, minutes: 50)))
        ..arrive(2, since: DateTime(2025, 12, 30, 9), missing: 3)
        ..arrive(3, since: today, missing: 0, blocked: true);
      await openPanel(
        tester,
        catalog: server,
        clock: () => today.add(const Duration(hours: 9)),
      );
      await tap(tester, received);

      expect(find.text('Still arriving'), findsOneWidget);
      expect(find.text('1 file is missing.'), findsOneWidget);
      expect(find.textContaining('30 Dec 2025 at 09:00'), findsOneWidget);
      expect(find.textContaining('Ask Ana Demo to open'), findsOneWidget);
      expect(find.textContaining('accept it under Phones'), findsOneWidget);

      server
        ..receive(5)
        ..arriving.removeRange(0, 2)
        ..arriving.single['id'] = 'i5';
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.text('Still arriving'), findsNothing);
    });

    testWidgets('approving takes the inspection out of the queue', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog()..receive(2));
      await tap(tester, find.text('Approve'));
      expect(find.textContaining('needs to be repaired'), findsOneWidget);
      await tap(tester, find.text('Keep reviewing'));
      expect(server.changes, isEmpty);

      await tap(tester, find.text('Approve'));
      await tap(tester, find.text('Approve inspection'));
      expect(find.text('Received, 1 to review'), findsOneWidget);
      expect(hung('i1'), findsNothing);
      expect(find.text('Approve'), findsNothing);
      expect(find.byType(Stamp), findsWidgets);
      expect(find.textContaining('Carla Demo, today at 10:00'), findsOneWidget);

      await tap(tester, find.text('Approved').first);
      expect(hung('i1'), findsOneWidget);
      expect(hung('i2'), findsNothing);
      await tap(tester, find.text('All'));
      expect(hung('i2'), findsOneWidget);
    });

    testWidgets('a double click opens a dialog and leaves it open', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog());
      final button = tester.getCenter(find.text('Approve'));
      final confirm = find.text('Approve inspection');
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(button);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(confirm, findsOneWidget);
      expect(server.changes, isEmpty);

      await tester.tapAt(button);
      await tester.pumpAndSettle();
      expect(confirm, findsNothing);
    });

    testWidgets('a double tap approves once', (tester) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Approve'));
      final approve = find.text('Approve inspection');
      await tester.tap(approve);
      await tester.tap(approve, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(server.changes, hasLength(1));
    });

    testWidgets('returning asks for the reason and shows the correction', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Return'));
      await tap(tester, find.text('Return inspection'));
      expect(find.textContaining('Say what the technician'), findsOneWidget);
      expect(server.changes, isEmpty);

      await tester.enterText(
        field('What to correct'),
        'Photo is blurred\nTake it again',
      );
      await tap(tester, find.text('Return inspection'));
      expect(server.lastChange, {
        'reason': 'Photo is blurred Take it again',
        'technicianId': 't1',
        'dueOn': '2026-12-22',
      });
      expect(find.text('Returned for correction'), findsOneWidget);
      expect(find.text('Photo is blurred Take it again'), findsOneWidget);
      expect(find.textContaining('still has to correct it'), findsOneWidget);
      expect(find.textContaining('Everything was reviewed'), findsOneWidget);

      await tap(tester, find.text('Change correction'));
      expect(find.text('Correction of EQ-000001'), findsOneWidget);
      await tap(tester, find.text('Cancel correction'));
      expect(find.text('The correction was cancelled.'), findsOneWidget);
      await tap(tester, find.text('Ask again'));
      expect(find.textContaining('still has to correct it'), findsOneWidget);

      await tap(tester, find.text('Board'));
      expect(find.text('Correction'), findsOneWidget);
      expect(find.text('EQ-000001'), findsNWidgets(2));
    });

    testWidgets('a refused return keeps the typed reason', (tester) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Return'));
      await tester.enterText(field('What to correct'), 'Wrong equipment');
      server.nextChange = refusal(422, 'validation_failed');
      await tap(tester, find.text('Return inspection'));
      expect(find.text('Wrong equipment'), findsOneWidget);
      expect(find.text('Received, 1 to review'), findsOneWidget);
    });

    testWidgets('someone who decided first is shown', (tester) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Approve'));
      server.review('i1', 'returned', reason: 'No access', by: 'Bea Demo');
      await tap(tester, find.text('Approve inspection'));
      expect(find.text('Approve inspection'), findsNothing);
      expect(find.text('No access'), findsOneWidget);
      expect(find.textContaining('Bea Demo'), findsOneWidget);
      expect(find.textContaining('to review'), findsNothing);
    });

    testWidgets('what others decide leaves the queue by itself', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog()..receive(2));
      server
        ..review('i1', 'approved', by: 'Bea Demo')
        ..review('i2', 'approved', by: 'Bea Demo');
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(hung('i2'), findsNothing);
      expect(find.textContaining('Everything was reviewed'), findsOneWidget);
      expect(find.textContaining('Bea Demo'), findsOneWidget);
      expect(find.text('Approve'), findsNothing);
    });

    testWidgets('evidence that changed can only be returned', (tester) async {
      await openDetails(tester, FakeCatalog()..sealProblem = 'copy_changed');
      expect(find.text('Approve'), findsNothing);
      expect(find.text('Return'), findsOneWidget);
      expect(find.text('Download report'), findsNothing);
    });

    testWidgets('a correction leads to what it corrects and back', (
      tester,
    ) async {
      final server = FakeCatalog()..receive(2, correctionOf: 'i1');
      await openDetails(tester, server);
      server.review('i1', 'returned', reason: 'No access');
      server.completed.add({
        'id': 'a99',
        'status': 'completed',
        'dueOn': '2026-12-22',
        'correctionOf': 'i1',
      });
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      await tap(tester, find.text('Open the correction'));
      expect(find.textContaining('that was returned'), findsOneWidget);
      await tap(tester, find.text('Open the returned one'));
      expect(find.text('No access'), findsOneWidget);
      expect(find.text('Correction'), findsOneWidget);
    });

    testWidgets('a late correction does not hide who still has to do it', (
      tester,
    ) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Return'));
      await tester.enterText(field('What to correct'), 'No access');
      await tap(tester, find.text('Return inspection'));
      server
        ..correctionTechnician = 'Bruno Demo'
        ..receive(2, correctionOf: 'i1');
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      expect(find.textContaining('arrived late'), findsOneWidget);
      expect(
        find.textContaining('Bruno Demo still has to correct it'),
        findsOneWidget,
      );
      expect(find.text('Change correction'), findsOneWidget);

      server
        ..technicianLeft = true
        ..receive(3);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      expect(find.textContaining('no longer has access'), findsOneWidget);
    });

    testWidgets('the report is downloaded', (tester) async {
      final server = await openDetails(tester, FakeCatalog());
      await tap(tester, find.text('Download report'));
      expect(requestsFor(server, '/inspections/i1/report'), 1);
      expect(find.text('Download report'), findsOneWidget);
    });

    testWidgets('a filter that did not load does not show another list', (
      tester,
    ) async {
      final server = FakeCatalog()..receive(1);
      var online = true;
      await openPanel(
        tester,
        catalog: server,
        answer: (request) => online
            ? server.answer(request)
            : throw http.ClientException('offline'),
      );
      await tap(tester, received);
      online = false;
      await tap(tester, find.text('Returned'));
      expect(hung('i1'), findsNothing);
      online = true;
      await tap(tester, find.text('Try again'));
      expect(find.textContaining('was returned yet'), findsOneWidget);
    });

    testWidgets('waiting for a lost phone stops and can come back', (
      tester,
    ) async {
      final server = FakeCatalog()
        ..arrive(1, since: today, blocked: true)
        ..arrive(2, since: today.add(const Duration(hours: 8, minutes: 55)));
      await openPanel(
        tester,
        catalog: server,
        clock: () => today.add(const Duration(hours: 9)),
      );
      await tap(tester, received);
      await tap(tester, find.text('Stop waiting'));
      expect(find.text('EQ-000001'), findsNothing);
      expect(find.text('EQ-000002'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      expect(find.text('EQ-000001'), findsOneWidget);
    });

    testWidgets('a new phone waits for the supervisor', (tester) async {
      final server = FakeCatalog();
      server.phones.last
        ..['revokedAt'] = '2026-12-22T12:00:00+00:00'
        ..['waitsForAcceptance'] = true;
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('Phones'));
      expect(find.textContaining('waiting for you to accept'), findsOneWidget);

      await tap(tester, find.text('Accept'));
      expect(find.textContaining('waiting for you to accept'), findsNothing);
      expect(server.changes.single.url.path, '/api/v1/devices/d2/restore');
    });

    testWidgets('a critical failure shows its ticket under the answer', (
      tester,
    ) async {
      final server = FakeCatalog()..receive(1, failed: true);
      server.ticket(
        1,
        state: 'opened',
        protocol: 'SF-000042',
        status: 'InProgress',
      );
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('EQ-000001'));
      expect(find.text('SF-000042'), findsOneWidget);
      expect(find.text('Being handled in SupportFlow'), findsOneWidget);
      expect(find.text('Try now'), findsNothing);
    });

    testWidgets('a ticket that waits is tried again and opens', (tester) async {
      final server = FakeCatalog()..receive(1, failed: true);
      final ticket = server.ticket(
        1,
        problem: 'unavailable',
        next: today.add(const Duration(hours: 9, minutes: 5)),
      );
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('Tickets, 1 not opened'));
      expect(
        find.text('SupportFlow did not answer. Next try today at 09:05.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Try now'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Trying now'), findsOneWidget);
      await tester.tap(find.text('Try now'));
      await tester.pump();
      expect(server.changes.map((request) => request.url.path), [
        '/api/v1/tickets/ticket-1-q1/retry',
      ]);

      ticket
        ..['state'] = 'opened'
        ..['protocol'] = 'SF-000042'
        ..['problem'] = null
        ..['nextAttemptAt'] = null
        ..['remoteStatus'] = 'Open';
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('SF-000042'), findsOneWidget);
      expect(find.textContaining('not started yet'), findsOneWidget);
      expect(find.text('Try now'), findsNothing);

      await tap(tester, find.text('See inspection'));
      expect(find.text('9.2 bar'), findsOneWidget);
      expect(find.text('Tickets'), findsOneWidget);
    });

    testWidgets('a ticket that SupportFlow lost is opened again', (
      tester,
    ) async {
      final server = FakeCatalog()..receive(1, failed: true);
      server
        ..ticket(1, state: 'opened', protocol: 'SF-000007', status: 'NotFound')
        ..hiddenTickets = 3;
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('Tickets, 3 not opened'));
      expect(find.textContaining('Only the newest tickets'), findsOneWidget);

      await tester.tap(find.text('Open it again'));
      await tester.pump();
      expect(server.changes.single.url.path, endsWith('/retry'));
      await tester.pump(const Duration(seconds: 15));
      await tester.pumpAndSettle();
    });

    testWidgets('trying again stops when nothing changes', (tester) async {
      final server = FakeCatalog()..receive(1, failed: true);
      server.ticket(1, problem: 'sign_in_refused', next: today);
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('Tickets, 1 not opened'));
      await tap(tester, find.text('Try now'));
      for (var second = 0; second < 14; second++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(find.text('Trying now'), findsNothing);
      expect(
        find.textContaining('refused the account of this server'),
        findsOneWidget,
      );

      server.nextChange = refusal(500, 'broken');
      await tap(tester, find.text('Try now'));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Trying now'), findsNothing);
    });

    testWidgets('without SupportFlow the ticket explains that it waits', (
      tester,
    ) async {
      final server = FakeCatalog()
        ..receive(1, failed: true)
        ..supportFlow = false;
      await openPanel(tester, catalog: server);
      await tap(tester, received);
      await tap(tester, find.text('Tickets'));
      expect(find.textContaining('is not connected'), findsOneWidget);
      await tap(tester, find.byTooltip('Close tickets'));

      server.ticket(1);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Tickets, 1 not opened'));
      expect(find.textContaining('opens by itself when it is'), findsOneWidget);
      expect(find.text('Try now'), findsNothing);
    });

    for (final (status, text) in const [
      ('Resolved', 'Resolved in SupportFlow'),
      ('Closed', 'Closed in SupportFlow'),
      ('Cancelled', 'Cancelled in SupportFlow'),
      ('NotFound', 'SupportFlow no longer has this ticket'),
      ('SomethingNew', 'Open in SupportFlow, not started yet'),
    ]) {
      testWidgets('a ticket that is $status says so', (tester) async {
        final server = FakeCatalog()..receive(1, failed: true);
        server.ticket(1, state: 'opened', protocol: 'SF-1', status: status);
        await openPanel(tester, catalog: server);
        await tap(tester, received);
        await tap(tester, find.text('Tickets'));
        expect(find.text(text), findsOneWidget);
      });
    }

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
      await tap(tester, received);
      await tap(tester, find.text('EQ-000001'));
      expect(find.text('Refused: evidence_changed.'), findsOneWidget);
    });

    testWidgets('a lost phone is blocked and accepted again', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, received);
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
      await tap(tester, received);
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
      await tap(tester, received);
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

  group('a reload', () {
    void reloadAt(WidgetTester tester, String location) {
      tester.platformDispatcher.defaultRouteNameTestValue = location;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
    }

    testWidgets('opens the same section', (tester) async {
      reloadAt(tester, '/received');
      await openPanel(tester, catalog: FakeCatalog()..receive(1));
      expect(hung('i1'), findsOneWidget);
    });

    for (final address in ['/nowhere', '/opening?from=//evil.test']) {
      testWidgets('of $address opens the board', (tester) async {
        reloadAt(tester, address);
        await openPanel(tester);
        expect(find.text('Next seven days'), findsOneWidget);
      });
    }

    testWidgets('without a session starts the next person at the board', (
      tester,
    ) async {
      reloadAt(tester, '/received');
      final signIn = FakeSignInService();
      await openApp(
        tester,
        signIn: signIn,
        server: FakeCatalog().answer,
        kind: AppKind.panel,
        home: panelRoute,
      );
      await tester.enterText(field('Email'), 'carla@demo.test');
      await tester.enterText(field('Password'), password);
      await tap(tester, find.text('Sign in'));
      expect(find.text('Next seven days'), findsOneWidget);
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
    for (final label in ['Board', 'Received, 3 to review', 'Equipment']) {
      final tag = tester.getRect(find.text(label));
      expect(tag.left >= 0 && tag.right <= screen.width, isTrue, reason: label);
    }
    expect(
      tester.getRect(find.text('Checklists')).right,
      lessThanOrEqualTo(screen.width),
    );

    await tap(tester, received);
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
      server
        ..ticket(1, state: 'attention', problem: 'refused')
        ..ticket(1, item: 'q2', problem: 'unavailable', next: today)
        ..ticket(2, state: 'opened', protocol: 'SF-000042', status: 'Open');
      await openPanel(tester, catalog: server);
      await expectReadable(tester, 'board');

      await tap(tester, received);
      await expectReadable(tester, 'received');
      await tap(tester, find.text('EQ-000002'));
      await expectReadable(tester, 'received details');
      await tap(tester, find.text('Return'));
      await expectReadable(tester, 'return');
      await tester.enterText(field('What to correct'), 'Blurred photo');
      await tap(tester, find.text('Return inspection'));
      await expectReadable(tester, 'returned');
      await tap(tester, find.text('All'));
      await tap(tester, find.text('EQ-000001'));
      await tap(tester, find.text('Approve'));
      await expectReadable(tester, 'approve');
      await tap(tester, find.text('Approve inspection'));
      await expectReadable(tester, 'approved');
      await tap(tester, find.text('Phones'));
      await expectReadable(tester, 'phones');
      await tap(tester, find.byTooltip('Close phones'));
      await tap(tester, find.text('Tickets, 2 not opened'));
      await expectReadable(tester, 'tickets');
      await tap(tester, find.byTooltip('Close tickets'));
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
      server
        ..ticket(12, problem: 'category_missing', next: today)
        ..ticket(10, state: 'attention', problem: 'refused')
        ..ticket(8, state: 'opened', protocol: 'SF-000042', status: 'Open');
      await openPanel(tester, catalog: server, size: size);
      expect(tester.takeException(), isNull);

      await tap(tester, received);
      expect(tester.takeException(), isNull, reason: 'received');
      await tap(tester, find.text('Phones'));
      await tap(tester, find.text('Block').first);
      expect(tester.takeException(), isNull, reason: 'phones');
      await tap(tester, find.byTooltip('Close phones'));
      await tap(tester, find.text('Tickets, 2 not opened'));
      expect(tester.takeException(), isNull, reason: 'tickets');
      await tap(tester, find.byTooltip('Close tickets'));
      await tap(tester, find.text('EQ-000012'));
      expect(find.text('9.2 bar'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'received details');
      await tap(tester, find.text('Approve'));
      expect(tester.takeException(), isNull, reason: 'approve');
      await tap(tester, find.text('Keep reviewing'));
      await tap(tester, find.text('Return'));
      await tester.enterText(
        field('What to correct'),
        'Photograph the gauge again from closer. ' * 12,
      );
      expect(tester.takeException(), isNull, reason: 'return');
      await tap(tester, find.text('Return inspection'));
      expect(find.text('Returned for correction'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'returned');
      await tap(tester, find.byTooltip('Close details'));
      await tap(tester, find.text('Board'));
      expect(find.text('Correction'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'board');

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
