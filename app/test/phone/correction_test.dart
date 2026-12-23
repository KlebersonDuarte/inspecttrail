import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/json.dart';
import 'package:inspecttrail/src/phone/inspection/review_page.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast.dart';
import 'open_phone.dart';
import 'phone_fixture.dart';

void main() {
  group('the store', () {
    late PhoneDatabase database;
    late DownloadStore downloads;
    late InspectionStore inspections;

    setUp(() {
      database = memoryDatabase();
      downloads = DownloadStore(database);
      inspections = InspectionStore(database, FakeDeviceKey());
    });
    tearDown(() => database.close());

    Future<Work> work() => inspections.watchWork('ana').first;

    Future<void> receive({bool corrected = true, bool assigned = true}) =>
        downloads.apply(
          phoneData(
            assignments: [if (assigned) assignment('e1', dueOn: '2026-12-21')],
            corrections: [if (corrected) correction('e1')],
          ),
          now,
        );

    Future<void> finish(String id) async {
      await inspections.saveAnswer(answer(id, 'v1-pin', value: passValue));
      await inspections.saveAnswer(answer(id, 'v1-pressure', value: '12'));
      await inspections.explainAbsence(id, 'Site is closed');
      await inspections.finish(id, now);
    }

    test('keeps an inspection and a correction apart', () async {
      await receive();
      expect((await work()).open, hasLength(2));

      final scanned = await inspections.watchEquipment('e1', 'ana').first;
      expect(scanned?.assignment?.id, 'a-e1');
      final chosen = await inspections
          .watchEquipment('e1', 'ana', assignmentId: 'c-e1')
          .first;
      expect(chosen?.returnReason, 'The photo is blurred');

      final regular = await inspections.start('e1', 'ana', now);
      final corrected = await inspections.start(
        'e1',
        'ana',
        now,
        assignmentId: 'c-e1',
      );
      expect(corrected, isNot(regular));
      expect(
        await inspections.start('e1', 'ana', now, assignmentId: 'c-e1'),
        corrected,
      );

      await finish(corrected);
      final left = await work();
      expect(left.waiting.single.inspection?.id, corrected);
      expect(left.open.single.inspection?.id, regular);

      final sealed = (await inspections.sealed(corrected))!;
      final document = jsonDecode(utf8.decode(sealed.document)) as Json;
      expect(document['correctionOf'], 'returned');
      expect(document['assignmentId'], 'c-e1');
      await finish(regular);
      final other = (await inspections.sealed(regular))!;
      expect(
        (jsonDecode(utf8.decode(other.document)) as Json)['correctionOf'],
        isNull,
      );
    });

    test('a cancelled correction keeps the answers and the reason', () async {
      await receive(assigned: false);
      final id = await inspections.start('e1', 'ana', now);
      await receive(corrected: false);

      final draft = (await work()).drafts.single;
      expect(draft.returnReason, 'The photo is blurred');
      expect(draft.assignment, isNull);
      expect(draft.startedForAnother, isFalse);
      await finish(id);
      final sealed = (await inspections.sealed(id))!;
      final document = jsonDecode(utf8.decode(sealed.document)) as Json;
      expect(document['correctionOf'], 'returned');
      expect(document['assignmentId'], 'c-e1');
    });

    test('starting again stays a correction', () async {
      await receive();
      final id = await inspections.start(
        'e1',
        'ana',
        now,
        assignmentId: 'c-e1',
      );
      final again = await inspections.startAgain(id, now);
      final draft = (await work()).drafts.single;
      expect(draft.inspection?.id, again);
      expect(draft.correctionOf, 'returned');
    });

    test('a refused correction can be done again', () async {
      await receive(assigned: false);
      final id = await inspections.start('e1', 'ana', now);
      await finish(id);
      await DeliveryStore(database).markRefused(id, 'Unknown checklist.');
      expect((await work()).open.single.correctionOf, 'returned');
      expect(await inspections.start('e1', 'ana', now), isNot(id));
    });

    test('decisions follow the last list', () async {
      await receive(corrected: false);
      final id = await inspections.start('e1', 'ana', now);
      await finish(id);
      final delivery = DeliveryStore(database);
      await delivery.markSent(id, now, receiptFor(id, utf8.encode('{}')));
      expect((await delivery.watchSent('ana').first).single.review, isNull);

      await downloads.apply(
        phoneData(reviews: [review(id, 'returned', reason: 'Blurred')]),
        now,
      );
      final sent = (await delivery.watchSent('ana').first).single;
      expect(sent.review?.decision, ReviewDecision.returned);
      final shown = await inspections.watchInspection(id, 'ana').first;
      expect(shown?.review?.reason, 'Blurred');

      await downloads.apply(phoneData(), now);
      expect((await delivery.watchSent('ana').first).single.review, isNull);
    });

    test('a server without corrections still works', () async {
      final data = PhoneData.fromJson({
        'technicianId': 'ana',
        'sites': [site()],
        'equipment': [equipment(1)],
        'checklists': [checklist()],
        'assignments': [assignment('e1')],
      });
      await downloads.apply(data, now);
      expect((await work()).open.single.correctionOf, isNull);
    });
  });

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).last,
      );

  Finder shelf(String label) => find.widgetWithText(FilledButton, label);

  const reason = 'The photo of the gauge is blurred';

  testWidgets('a returned inspection is corrected and sent', (tester) async {
    final server = technicianServer()
      ..assignments.clear()
      ..corrections.add(correction('e1', reason: reason));
    await openPhone(tester, server: server.answer);
    expect(find.text('Correction'), findsOneWidget);
    await tap(tester, find.text('See what to correct'));
    expect(find.text(reason), findsOneWidget);
    await tap(tester, shelf('Start correction'));

    expect(find.text('Question 1 of 4'), findsOneWidget);
    await tap(tester, find.text(reason));
    expect(find.text('What to correct'), findsOneWidget);
    await tap(tester, find.text('Keep inspecting'));
    expect(find.text('What to correct'), findsNothing);

    await tap(tester, find.byTooltip('Leave and continue later'));
    await tap(tester, find.text('Continue this inspection'));
    expect(find.text(reason), findsOneWidget);
  });

  testWidgets('both works of an equipment open what was chosen', (
    tester,
  ) async {
    final server = technicianServer()
      ..corrections.add(correction('e1', reason: reason, dueOn: '2026-12-30'));
    await openPhone(tester, server: server.answer);
    expect(find.text('EQ-000001'), findsNWidgets(2));

    await tap(tester, find.text('Correction'));
    expect(find.text(reason), findsOneWidget);
    expect(shelf('Start correction'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Open this equipment'));
    expect(find.text(reason), findsNothing);
    expect(shelf('Start inspection'), findsOneWidget);
  });

  testWidgets('a correction cancelled while it is open is not started', (
    tester,
  ) async {
    final server = technicianServer()
      ..assignments.clear()
      ..corrections.add(correction('e1', reason: reason));
    final database = await openPhone(tester, server: server.answer);
    await tap(tester, find.text('See what to correct'));
    await DownloadStore(database)
        .apply(phoneData(technician: 't1', checklists: [checklist()]), now);
    await tester.pumpAndSettle();
    expect(find.text(reason), findsNothing);
    expect(shelf('Start correction'), findsNothing);
    expect(find.textContaining('Not assigned to you'), findsOneWidget);
  });

  Future<PhoneDatabase> openSent(WidgetTester tester, String decision) async {
    final database = memoryDatabase();
    await DownloadStore(database).apply(phoneData(technician: 't1'), now);
    final store = InspectionStore(database, FakeDeviceKey());
    final id = await store.start('e1', 't1', now);
    await store.saveAnswer(answer(id, 'v1-pin', value: passValue));
    await store.saveAnswer(answer(id, 'v1-pressure', value: '12'));
    await store.explainAbsence(id, 'Site is closed');
    await store.finish(id, now);
    await DeliveryStore(database)
        .markSent(id, now, receiptFor(id, utf8.encode('{}')));
    final server = technicianServer()
      ..assignments.clear()
      ..reviews.add(
        review(id, decision, reason: decision == 'returned' ? reason : null),
      );
    await openPhone(tester, server: server.answer, database: database);
    addTearDown(database.close);
    return database;
  }

  testWidgets('the technician sees what was approved', (tester) async {
    await openSent(tester, 'approved');
    await scrollTo(tester, find.text('Approved'));
    await tap(tester, find.text('Approved'));
    expect(find.textContaining('Approved today'), findsOneWidget);
    expect(find.text('Returned for correction'), findsNothing);
  });

  testWidgets('the technician sees why it was returned', (tester) async {
    await openSent(tester, 'returned');
    await scrollTo(tester, find.text('Returned for correction'));
    await tap(tester, find.text('Returned for correction'));
    await scrollTo(tester, find.text(reason));
    expect(find.text('Returned for correction'), findsOneWidget);
    expect(find.text(reason), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('a correction is readable in the ${brightness.name} theme', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final server = technicianServer()
        ..assignments.clear()
        ..corrections.add(correction('e1', reason: reason));
      await openPhone(tester, server: server.answer);
      await expectReadable(tester, 'home');
      await tap(tester, find.text('See what to correct'));
      await expectReadable(tester, 'equipment');
      await tap(tester, shelf('Start correction'));
      await expectReadable(tester, 'question');
      await tap(tester, find.text(reason));
      await expectReadable(tester, 'reason');
    });
  }

  for (final (name, size, scale) in const [
    ('a small phone with large text', Size(320, 568), 2.0),
    ('a phone lying down', Size(844, 390), 1.0),
    ('a tablet', Size(820, 1180), 1.3),
  ]) {
    testWidgets('a long reason fits $name', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final long = 'Photograph the gauge again from closer. ' * 12;
      final server = technicianServer()
        ..assignments.clear()
        ..corrections.add(correction('e1', reason: long));
      await openPhone(tester, server: server.answer, size: size);
      expect(tester.takeException(), isNull, reason: 'home');
      await tap(tester, find.text('See what to correct'));
      expect(tester.takeException(), isNull, reason: 'equipment');
      await tap(tester, shelf('Start correction'));
      expect(tester.takeException(), isNull, reason: 'question');
      final banner = find.text(long);
      expect(banner, size.height < 480 ? findsNothing : findsOneWidget);
      await tap(
        tester,
        size.height < 480 ? find.byTooltip('What to correct') : banner,
      );
      expect(tester.takeException(), isNull, reason: 'reason');
      await tap(tester, find.text('Keep inspecting'));
      for (final button in [
        'Next question',
        'Next question',
        'Next question',
        'Review answers',
      ]) {
        await tap(tester, shelf(button));
      }
      expect(tester.takeException(), isNull, reason: 'review');
      await tester.scrollUntilVisible(
        find.text('What to correct'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ReviewPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.takeException(), isNull, reason: 'reason to review');
    });
  }
}
