import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:material_ui/material_ui.dart';

import 'open_phone.dart';
import 'phone_fixture.dart';

void main() {
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);
  Finder shelf(String label) => find.widgetWithText(FilledButton, label);

  Future<Map<String, Answer>> saved(PhoneDatabase database) async => {
    for (final answer in await database.select(database.answers).get())
      answer.itemId: answer,
  };

  testWidgets('an inspection is answered, reviewed and finished', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tap(tester, find.text('EQ-000001'));
    expect(find.text('What to check'), findsOneWidget);
    await tap(tester, shelf('Start inspection'));

    expect(find.text('Question 1 of 4'), findsOneWidget);
    await tap(tester, find.text('Pass'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.text('Question 2 of 4'), findsOneWidget);
    await tester.enterText(field('Reading'), '9,5');
    await tester.pumpAndSettle();
    expect(find.text('Outside the limits'), findsOneWidget);
    await tester.enterText(field('What did you find?'), 'Needle is low');
    await tap(tester, shelf('Next question'));

    await tap(tester, find.text('Not applicable to this equipment'));
    await tap(tester, shelf('Next question'));
    await tester.enterText(field('Answer'), 'SN-88');
    await tap(tester, shelf('Review answers'));

    expect(find.text('1 question still needs an answer.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(shelf('Finish inspection')).onPressed,
      isNull,
    );
    await tap(tester, find.text('Needs an answer'));
    await tester.enterText(field('Why does it not apply?'), 'No pin');
    await tap(tester, shelf('Next question'));
    await tap(tester, shelf('Review answers'));

    expect(find.text('Ready to finish. 1 item failed.'), findsOneWidget);
    await tap(tester, shelf('Finish inspection'));
    expect(find.text('Failed'), findsOneWidget);
    expect(find.textContaining('Your supervisor can see it'), findsOneWidget);

    await tap(tester, shelf('Back to my inspections'));
    await tester.scrollUntilVisible(
      find.text('EQ-000001'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sent to the server'), findsOneWidget);

    final answers = await saved(database);
    expect(answers['c1-v1-1']?.value, '9,5');
    expect(answers['c1-v1-1']?.note, 'Needle is low');
    expect(answers['c1-v1-2']?.notApplicable, isTrue);
  });

  testWidgets('continues after a forced stop without a network', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));
    await tap(tester, find.text('Fail'));
    await tester.enterText(field('What did you find?'), 'Boxes in fro');
    await tester.pumpWidget(const SizedBox());

    await openPhone(
      tester,
      database: database,
      server: (_) => throw http.ClientException('offline'),
    );
    expect(find.text('1 of 4 answered'), findsOneWidget);
    await tap(tester, find.text('EQ-000001'));

    expect(find.text('Question 2 of 4'), findsOneWidget);
    await tap(tester, find.byTooltip('Previous question'));
    expect(find.text('Boxes in fro'), findsOneWidget);
    await tap(tester, find.byTooltip('Leave and continue later'));
    expect(find.text('1 of 4 answered'), findsOneWidget);
  });

  testWidgets('a hurried second tap never skips a question', (tester) async {
    await openPhone(tester, animations: true);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));

    await tester.tap(find.text('Pass'));
    await tester.pump(const Duration(milliseconds: 570));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(shelf('Next question'));
    await tester.pumpAndSettle();
    expect(find.text('Question 2 of 4'), findsOneWidget);

    await tester.tap(shelf('Next question'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(shelf('Next question'));
    await tester.pumpAndSettle();
    expect(find.text('Question 3 of 4'), findsOneWidget);

    await tap(tester, shelf('Next question'));
    expect(find.text('Question 4 of 4'), findsOneWidget);
  });

  testWidgets('a changed mind keeps the last answer and does not advance', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));
    await tester.tap(find.text('Pass'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Fail'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Question 1 of 4'), findsOneWidget);
    expect((await saved(database))['c1-v1-0']?.value, failValue);
  });

  testWidgets('discarding asks first and gives the inspection back', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));
    await tap(tester, find.byTooltip('Discard inspection'));
    await tap(tester, find.text('Keep inspecting'));
    expect(find.text('Question 1 of 4'), findsOneWidget);

    await tap(tester, find.byTooltip('Discard inspection'));
    await tap(tester, find.text('Discard answers'));
    expect(find.text('Hello, Ana Demo'), findsOneWidget);
    expect(find.text('2 days overdue'), findsOneWidget);
    expect(await database.select(database.inspections).get(), isEmpty);
  });

  group('scanner', () {
    late ValueChanged<String> read;

    Future<PhoneDatabase> openScanner(WidgetTester tester) async {
      final database = await openPhone(
        tester,
        camera: (onCode, overlay) {
          read = onCode;
          return ColoredBox(color: Colors.grey, child: overlay);
        },
      );
      await tap(tester, shelf('Scan equipment'));
      return database;
    }

    testWidgets('opens the equipment of the tag', (tester) async {
      await openScanner(tester);
      read('EQ-000009');
      read('EQ-000009');
      await tester.pumpAndSettle();

      expect(find.text('Patient hoist, room 12'), findsOneWidget);
      expect(
        find.text('Not assigned to you. You can inspect it anyway.'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Hello, Ana Demo'), findsOneWidget);
    });

    testWidgets('explains a code it cannot use and keeps reading', (
      tester,
    ) async {
      await openScanner(tester);
      read('https://example.com/menu');
      await tester.pumpAndSettle();
      expect(
        find.text('This QR code is not from an equipment tag.'),
        findsOneWidget,
      );
      read('EQ-000099');
      await tester.pumpAndSettle();
      expect(find.textContaining('EQ-000099 is not on this phone'), findsOne);
      read('EQ-000002');
      await tester.pumpAndSettle();
      expect(find.text('What to check'), findsOneWidget);
    });

    testWidgets('a damaged label is typed', (tester) async {
      await openScanner(tester);
      await tap(tester, shelf('Type the code'));
      await tap(tester, shelf('Find equipment'));
      expect(find.text('Type the number printed on the tag.'), findsOneWidget);

      await tester.enterText(field('Number on the tag'), '2');
      await tap(tester, shelf('Find equipment'));
      expect(find.text('Fire extinguisher, cold room'), findsOneWidget);
    });
  });

  testWidgets('the keyboard of a small phone does not cover the answer', (
    tester,
  ) async {
    const keyboard = 260.0;
    const size = Size(320, 568);
    await openPhone(tester, size: size);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));
    await tap(tester, shelf('Next question'));
    await tap(tester, field('Reading'));
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.byType(EditableText)).dy,
      lessThanOrEqualTo(size.height - keyboard),
    );
  });

  for (final (name, size, scale) in const [
    ('a small phone', Size(320, 568), 1.0),
    ('a small phone with large text', Size(320, 568), 2.0),
    ('a phone lying down', Size(844, 390), 1.0),
    ('a tablet', Size(820, 1180), 1.3),
  ]) {
    testWidgets('every screen fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final database = memoryDatabase();
      addTearDown(database.close);
      await openPhone(tester, database: database, size: size);
      expect(tester.takeException(), isNull, reason: 'home');

      await tap(tester, shelf('Scan equipment'));
      expect(tester.takeException(), isNull, reason: 'scanner');
      await tap(tester, shelf('Type the code'));
      expect(tester.takeException(), isNull, reason: 'typed code');
      await tester.enterText(field('Number on the tag'), '1');
      await tap(tester, shelf('Find equipment'));
      expect(tester.takeException(), isNull, reason: 'equipment');

      await tap(tester, shelf('Start inspection'));
      expect(tester.takeException(), isNull, reason: 'pass or fail');
      await tap(tester, find.text('Fail'));
      await tap(tester, shelf('Next question'));
      await tester.enterText(field('Reading'), '12');
      await tap(tester, shelf('Next question'));
      await tap(tester, find.text('Not applicable to this equipment'));
      await tap(tester, shelf('Next question'));
      await tap(tester, shelf('Review answers'));
      expect(tester.takeException(), isNull, reason: 'review');

      final store = InspectionStore(database);
      final id =
          (await store.watchWork('t1').first).drafts.single.inspection!.id;
      for (final item in ['c1-v1-2', 'c1-v1-3']) {
        await store.saveAnswer(answer(id, item, value: passValue));
      }
      await tester.pumpAndSettle();
      await tap(tester, shelf('Finish inspection'));
      expect(tester.takeException(), isNull, reason: 'finished');
      await tap(tester, shelf('Back to my inspections'));
      expect(tester.takeException(), isNull, reason: 'home at the end');
    });
  }
}
