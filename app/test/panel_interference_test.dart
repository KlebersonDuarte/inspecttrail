import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/design/palette.dart';
import 'package:inspecttrail/src/panel/catalog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_catalog.dart';
import 'open_panel.dart';
import 'tap.dart';

/// What happens when two things happen at once: other people, late answers,
/// another window size and a person who does not wait.
void main() {
  bool Function(http.Request) sent(String method, String path) =>
      (request) => request.method == method && request.url.path.endsWith(path);

  final prompt = field('What to check').first;

  Future<void> edit(WidgetTester tester, String text) async {
    await tap(tester, find.text('Checklists'));
    await tap(tester, find.text('Edit into version 2'));
    await tester.enterText(prompt, text);
    await tester.pumpAndSettle();
  }

  Future<void> publish(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Publish version 2');
    await tap(tester, button);
    await tester.tap(button.last);
    await tester.pumpAndSettle();
  }

  CatalogController catalog(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.text('InspectTrail')))
          .read(catalogProvider.notifier);

  List<Object?> prompts(http.Request request) => [
    for (final item in (jsonDecode(request.body) as Json)['items']! as List)
      (item as Json)['prompt'],
  ];

  group('a checklist draft', () {
    testWidgets('closing the new checklist while it saves keeps the panel', (
      tester,
    ) async {
      final server = FakeCatalog();
      final gate = Gate(server, sent('POST', '/checklists'));
      await openPanel(tester, catalog: server, answer: gate.answer);
      await tap(tester, find.text('Checklists'));
      await tap(tester, find.text('New checklist'));
      await tester.enterText(field('Name'), 'Ladder');
      await tester.tap(find.text('Create checklist'));
      await tester.pump();
      await tester.tap(find.text('Close'));
      await tester.pump(const Duration(milliseconds: 60));
      gate.release();
      await tester.pumpAndSettle();

      expect(find.text('Ladder'), findsWidgets);
      expect(find.text('Checklists'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('discarded text leaves the screen and is not published', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await edit(tester, 'Saved text');
      await tap(tester, find.text('Save draft'));
      await tester.enterText(prompt, 'Discarded text');
      await tester.pumpAndSettle();
      await tap(tester, find.text('New checklist'));
      await tap(tester, find.text('Discard changes'));
      await tap(tester, find.text('Close'));

      expect(find.text('Discarded text'), findsNothing);
      expect(find.text('Saved text'), findsOneWidget);
      await publish(tester);
      expect(
        server.changes.where((request) => request.method == 'PUT').map(prompts),
        everyElement(isNot(contains('Discarded text'))),
      );
    });

    testWidgets('the current tab and the current checklist ask nothing', (
      tester,
    ) async {
      await openPanel(tester);
      await edit(tester, 'Unsaved text');
      await tap(tester, find.text('Draft of version 2'));
      await tap(tester, find.text('Fire extinguisher').first);

      expect(find.text('Discard your changes?'), findsNothing);
      expect(find.text('Unsaved text'), findsOneWidget);
    });

    testWidgets('typed text survives another window size', (tester) async {
      await openPanel(tester);
      await edit(tester, 'Unsaved text');

      for (final width in [800.0, 1360.0, 400.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();
        expect(find.text('Unsaved text'), findsOneWidget, reason: '$width');
      }
      await tap(tester, find.text('Lifting hoist'));
      expect(find.text('Discard your changes?'), findsOneWidget);
    });

    for (final (choice, kept) in const [
      ('Close', 'Mine'),
      ('Open the newer one', 'Theirs'),
      ('Replace it with mine', 'Mine'),
    ]) {
      testWidgets('of two supervisors is not lost: $choice', (tester) async {
        final server = await openPanel(tester);
        await edit(tester, 'Mine');
        final theirs =
            http.Request(
                'PUT',
                Uri.parse('http://api.test/api/v1/checklists/c1/draft'),
              )
              ..body = jsonEncode({
                'version': 2,
                'revision': null,
                'items': [
                  {
                    'prompt': 'Theirs',
                    'kind': 'pass_fail',
                    'required': true,
                    'photoOnFailure': false,
                    'critical': false,
                  },
                ],
              });
        expect(server.answer(theirs).statusCode, 200);

        await publish(tester);
        expect(find.text('Someone else changed this draft'), findsOneWidget);
        expect(
          server.requests.where((r) => r.url.path.endsWith('/publish')),
          isEmpty,
        );
        await tap(tester, find.text(choice));
        expect(find.text(kept), findsOneWidget);

        final saved = server.changes.where((r) => r.method == 'PUT').last;
        if (choice == 'Replace it with mine') {
          expect(prompts(saved), contains('Mine'));
          expect(find.text('Version 2 published.'), findsOneWidget);
        }
        if (choice == 'Open the newer one') {
          await tap(tester, find.text('Lifting hoist'));
          expect(find.text('Discard your changes?'), findsNothing);
        }
      });
    }

    testWidgets('publishing ends well after the person went elsewhere', (
      tester,
    ) async {
      final server = FakeCatalog();
      final gate = Gate(server, sent('POST', '/publish'));
      await openPanel(tester, catalog: server, answer: gate.answer);
      await edit(tester, 'Path is clear');
      final button = find.widgetWithText(FilledButton, 'Publish version 2');
      await tap(tester, button);
      await tester.tap(button.last);
      await tester.pumpAndSettle();
      expect(gate.held, 1);
      await tap(tester, find.text('Lifting hoist'));
      gate.release();
      await tester.pumpAndSettle();

      expect(find.text('Version 2 published.'), findsOneWidget);
      expect(find.text('Emergency stop works'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new first checklist does not take the open one away', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await edit(tester, 'Unsaved text');
      server
        ..checklists.insert(0, {
          ...server.checklists[1],
          'id': 'c0',
          'name': 'Air filter',
        })
        ..receive(1);
      await tester.pump(const Duration(seconds: 31));
      await tester.pumpAndSettle();

      expect(find.text('Air filter'), findsOneWidget);
      expect(find.text('Unsaved text'), findsOneWidget);
    });

    testWidgets('typing waits while the draft is saved', (tester) async {
      final server = FakeCatalog();
      final gate = Gate(server, sent('PUT', '/draft'));
      await openPanel(tester, catalog: server, answer: gate.answer);
      await edit(tester, 'First');
      await tester.ensureVisible(find.text('Save draft'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save draft'));
      await tester.pumpAndSettle();
      expect(
        FocusManager.instance.primaryFocus?.context?.widget,
        isNot(isA<EditableText>()),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      gate.release();
      await tester.pumpAndSettle();

      await tester.enterText(prompt, 'Second');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Lifting hoist'));
      expect(find.text('Discard your changes?'), findsOneWidget);
    });

    testWidgets('leaving the panel asks first', (tester) async {
      await openPanel(tester);
      await edit(tester, 'Unsaved text');
      await tap(tester, find.text('Equipment').first);
      await tap(tester, find.byTooltip('Sign out'));
      await tap(tester, find.text('Keep editing'));
      await tap(tester, find.text('Checklists'));
      expect(find.text('Unsaved text'), findsOneWidget);

      await tap(tester, find.byTooltip('Sign out'));
      await tap(tester, find.text('Discard changes'));
      expect(find.text('Email'), findsOneWidget);
    });
  });

  group('the catalog', () {
    testWidgets('an edit does not undo what someone else changed', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('EQ-000002'));
      await tap(tester, find.text('Edit'));
      server.equipment[1]['siteId'] = 's2';
      await tester.enterText(field('Name'), 'Extinguisher, cold room 2');
      await tap(tester, find.text('Save changes'));

      expect(server.lastChange, {'name': 'Extinguisher, cold room 2'});
      expect(server.equipment[1]['siteId'], 's2');
    });

    testWidgets('an edit without changes sends nothing', (tester) async {
      final server = await openPanel(tester);
      await tap(tester, find.text('Equipment'));
      await tap(tester, find.text('EQ-000002'));
      await tap(tester, find.text('Edit'));
      await tap(tester, find.text('Save changes'));

      expect(server.changes, isEmpty);
      expect(find.text('Save changes'), findsNothing);
    });

    for (final bothFail in [false, true]) {
      testWidgets('a failed move returns only its tag, both: $bothFail', (
        tester,
      ) async {
        final server = FakeCatalog();
        final gate = Gate(server, (request) => request.method == 'PATCH');
        await openPanel(tester, catalog: server, answer: gate.answer);
        final controller = catalog(tester);
        final before = controller.state.requireValue.assignments;
        final first = before[0];
        final second = before[1];
        Future<Object?> move(int index) => controller
            .move(before[index], 't3', today.add(const Duration(days: 5)))
            .then<Object?>((_) => null, onError: (Object error) => error);
        final moves = [move(0), move(1)];
        await tester.pump();
        expect(gate.held, 2);
        gate.fail();
        await tester.pump();
        bothFail ? gate.fail() : gate.release();
        await tester.pumpAndSettle();
        final outcomes = await Future.wait(moves);
        await tester.pumpAndSettle();

        final now = controller.state.requireValue;
        expect(outcomes.first, isNotNull);
        expect(now.assignmentWith(first.id)!.technicianId, first.technicianId);
        expect(
          now.assignmentWith(second.id)!.technicianId,
          bothFail ? second.technicianId : 't3',
        );
      });
    }

    testWidgets('finished work leaves the board with the filter too', (
      tester,
    ) async {
      final server = await openPanel(tester);
      await tap(tester, find.textContaining('Received').first);
      server
        ..receive(3)
        ..assignments.removeWhere((item) => item['equipmentId'] == 'e3');
      await tap(tester, find.text('All'));

      final board = catalog(tester).state.requireValue;
      expect(
        board.assignments.map((item) => item.equipmentId),
        isNot(contains('e3')),
      );
    });
  });

  for (final (size, scale) in const [
    (Size(683, 325), 1.0),
    (Size(800, 360), 1.0),
    (Size(800, 300), 1.0),
    (Size(640, 360), 2.0),
  ]) {
    testWidgets('a low window still reaches everything, $size at $scale', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openPanel(
        tester,
        catalog: FakeCatalog()..receive(1, failed: true),
        size: size,
      );
      expect(tester.takeException(), isNull, reason: 'board');
      for (final text in ['Refresh', 'Ana Demo', 'Not assigned']) {
        await tester.ensureVisible(find.text(text).first);
        await tester.pumpAndSettle();
        final place = tester.getRect(find.text(text).first);
        expect(place.top, greaterThanOrEqualTo(0), reason: text);
        expect(place.top, lessThan(size.height), reason: text);
        expect(find.text(text).hitTestable(), findsWidgets, reason: text);
      }
      for (final section in ['Received', 'Equipment', 'Checklists']) {
        await tap(tester, find.textContaining(section).first);
        expect(tester.takeException(), isNull, reason: section);
      }
    });
  }

  testWidgets('a published checklist stays readable with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openPanel(tester, size: const Size(320, 780));
    await tap(tester, find.text('Checklists'));

    expect(tester.takeException(), isNull);
    final question = find.text('Nothing blocks access to the extinguisher');
    expect(tester.getSize(question).width, greaterThan(150));
  });

  for (final brightness in Brightness.values) {
    testWidgets('the decision shows where the keyboard is, $brightness', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openPanel(tester, catalog: FakeCatalog()..receive(1));
      await tap(tester, find.textContaining('Received').first);
      await tap(tester, find.text('EQ-000001'));

      for (final (label, background) in const [
        ('Return', null),
        ('Approve', Palette.tag),
      ]) {
        final button = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text(label),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        );
        BorderSide? side(Set<WidgetState> states) =>
            button.style!.side!.resolve(states);
        final focused = side({WidgetState.focused})!;
        expect(focused, isNot(side({})), reason: label);
        expect(focused.width, 3, reason: label);
        expect(focused.color, isNot(background), reason: label);
      }
    });
  }
}
