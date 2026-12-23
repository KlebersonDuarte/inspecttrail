import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

import 'phone_fixture.dart';

void main() {
  late PhoneDatabase database;
  late DownloadStore downloads;
  late InspectionStore inspections;

  setUp(() {
    database = memoryDatabase();
    downloads = DownloadStore(database);
    inspections = InspectionStore(database, FakeDeviceKey());
  });
  tearDown(() => database.close());

  Future<Work> work([String technician = 'ana']) =>
      inspections.watchWork(technician).first;

  Future<void> complete(String id, {String version = 'v1'}) async {
    await inspections.saveAnswer(answer(id, '$version-pin', value: passValue));
    await inspections.saveAnswer(answer(id, '$version-pressure', value: '12'));
    await inspections.explainAbsence(id, 'Site is closed');
  }

  test('assignments come by due date and only for their technician', () async {
    await downloads.apply(
      phoneData(
        assignments: [
          assignment('e1', dueOn: '2026-12-24'),
          assignment('e2', dueOn: '2026-12-20'),
        ],
      ),
      now,
    );
    expect((await work()).open.map((item) => item.equipment.code), [
      'EQ-000002',
      'EQ-000001',
    ]);
    expect((await work('bruno')).isEmpty, isTrue);
    expect(await downloads.watchLast('ana').first, now.toLocal());
    expect(await downloads.watchLast('bruno').first, isNull);
  });

  test('a new download removes what the server no longer sends', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    await downloads.apply(phoneData(equipment: [equipment(2)]), now);

    expect((await work()).isEmpty, isTrue);
    expect(await inspections.findByCode('EQ-000001'), isNull);
    expect(await inspections.findByCode('EQ-000002'), isNotNull);
  });

  test('starting again continues the same draft', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final ids = await Future.wait([
      inspections.start('e1', 'ana', now),
      inspections.start('e1', 'ana', now),
    ]);
    expect(ids.toSet(), hasLength(1));
    expect((await work()).open.single.assignment?.id, 'a-e1');
  });

  test('a draft keeps its version until it is finished', () async {
    await downloads.apply(phoneData(), now);
    final draft = await inspections.start('e1', 'ana', now);
    await inspections.saveAnswer(answer(draft, 'v1-pin', value: passValue));

    await downloads.apply(
      phoneData(checklists: [checklist(version: 'v2', number: 2)]),
      now,
    );
    final open = (await inspections.watchInspection(draft, 'ana').first)!;
    expect(open.version?.number, 1);
    expect(open.assessment.answered, 1);

    final other = await inspections.watchEquipment('e2', 'ana').first;
    expect(other?.version?.number, 2);
  });

  test(
    'a draft survives a cancelled assignment and inactive equipment',
    () async {
      await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
      final draft = await inspections.start('e1', 'ana', now);
      await downloads.apply(phoneData(equipment: [equipment(2)]), now);

      final open = (await work()).open.single;
      expect(open.inspection?.id, draft);
      expect(open.equipment.available, isFalse);

      await complete(draft);
      await inspections.finish(draft, now);
      expect((await work()).waiting.single.inspection?.assignmentId, 'a-e1');
    },
  );

  test(
    'a scanned inspection completes the assignment that came later',
    () async {
      await downloads.apply(phoneData(), now);
      final draft = await inspections.start('e1', 'ana', now);
      await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
      expect((await work()).open.single.dueOn, DateTime(2026, 12, 22));

      await complete(draft);
      await inspections.finish(draft, now);
      final after = await work();
      expect(after.open, isEmpty);
      expect(after.waiting.single.inspection?.assignmentId, 'a-e1');
    },
  );

  group('a draft of an earlier assignment', () {
    late String draft;

    setUp(() async {
      await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
      draft = await inspections.start('e1', 'ana', now);
      await complete(draft);
      await inspections.sign(draft, 'Rosa', signature, now);
      await downloads.apply(phoneData(), now);
      expect((await work()).open.single.startedForAnother, isFalse);
      await downloads.apply(
        phoneData(assignments: [assignment('e1', id: 'a-new')]),
        now,
      );
      expect((await work()).open.single.startedForAnother, isTrue);
    });

    test('continues for the new one after a new signature', () async {
      await inspections.continueForAssignment(draft);

      final open = (await work()).open.single;
      expect(open.startedForAnother, isFalse);
      expect(open.assessment.answered, 2);
      expect(open.isSigned, isFalse);
      expect(open.files, isEmpty);
      await inspections.explainAbsence(draft, 'Closed');
      await inspections.finish(draft, now);
      expect((await work()).waiting.single.inspection?.assignmentId, 'a-new');
    });

    test('finishes for its own when the list changed in the middle', () async {
      await inspections.finish(draft, now);

      final seen = await work();
      expect(seen.waiting.single.inspection?.assignmentId, 'a-e1');
      expect(seen.open.single.assignment?.id, 'a-new');
    });

    test('starts again without the old answers', () async {
      final again = await inspections.startAgain(draft, now);

      final open = (await work()).open.single;
      expect(open.inspection?.id, again);
      expect(open.inspection?.assignmentId, 'a-new');
      expect(open.answers, isEmpty);
      expect(await database.select(database.answers).get(), isEmpty);
    });
  });

  test('equipment tells what was already finished on it', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final id = await inspections.start('e1', 'ana', now);
    await complete(id);
    expect(
      (await inspections.watchEquipment('e1', 'ana').first)?.previous,
      isNull,
    );
    await inspections.finish(id, now);

    final seen = await inspections.watchEquipment('e1', 'ana').first;
    expect(seen?.previous?.id, id);
    expect(seen?.inspection, isNull);
    expect(
      (await inspections.watchEquipment('e1', 'bruno').first)?.previous,
      isNull,
    );
  });

  test('the list of another person takes the date of mine away', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    await downloads.apply(phoneData(technician: 'bruno'), now);

    expect(await downloads.watchLast('ana').first, isNull);
    expect(await downloads.watchLast('bruno').first, now.toLocal());
  });

  test('an incomplete inspection does not finish', () async {
    await downloads.apply(phoneData(), now);
    final draft = await inspections.start('e1', 'ana', now);
    await inspections.saveAnswer(answer(draft, 'v1-pin', value: passValue));

    await expectLater(inspections.finish(draft, now), throwsStateError);
    expect((await work()).drafts, hasLength(1));
  });

  test('a finished inspection does not change', () async {
    await downloads.apply(phoneData(), now);
    final draft = await inspections.start('e1', 'ana', now);
    await complete(draft);
    expect(await inspections.finish(draft, now), InspectionResult.passed);

    await expectLater(
      inspections.saveAnswer(answer(draft, 'v1-pin', value: failValue)),
      throwsStateError,
    );
    await expectLater(inspections.discard(draft), throwsStateError);
    await expectLater(inspections.finish(draft, now), throwsStateError);
    expect((await work()).waiting.single.assessment.failures, 0);
  });

  test('the same equipment can be inspected again after finishing', () async {
    await downloads.apply(phoneData(), now);
    final first = await inspections.start('e1', 'ana', now);
    await complete(first);
    await inspections.finish(first, now);
    final second = await inspections.start('e1', 'ana', now);

    expect(second, isNot(first));
    expect((await work()).open, hasLength(1));
    expect((await work()).waiting, hasLength(1));
  });

  test('a discarded draft gives the assignment back', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final draft = await inspections.start('e1', 'ana', now);
    await complete(draft);
    await inspections.discard(draft);

    expect((await work()).open.single.inspection, isNull);
    expect(await database.select(database.answers).get(), isEmpty);
  });

  test('drafts of one person are hidden from another and come back', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final draft = await inspections.start('e1', 'ana', now);
    await downloads.apply(
      phoneData(technician: 'bruno', equipment: [equipment(2)]),
      now,
    );
    expect((await work('bruno')).isEmpty, isTrue);
    expect(await inspections.watchInspection(draft, 'bruno').first, isNull);
    expect((await work()).open.single.inspection?.id, draft);
  });

  test('every saved answer is there after a forced stop', () async {
    final folder = await Directory.systemTemp.createTemp('inspecttrail');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/phone.sqlite');

    final before = PhoneDatabase(NativeDatabase(file));
    await DownloadStore(before).apply(phoneData(), now);
    final store = InspectionStore(before, FakeDeviceKey());
    final draft = await store.start('e1', 'ana', now);
    await store.saveAnswer(answer(draft, 'v1-notes', value: 'Half a sent'));

    // The first connection is still open, as when the system kills the app.
    final after = PhoneDatabase(NativeDatabase(file));
    final open = await InspectionStore(
      after,
      FakeDeviceKey(),
    ).watchInspection(draft, 'ana').first;
    expect(open?.answers['v1-notes']?.value, 'Half a sent');
    expect(open?.inspection?.startedAt.toUtc(), now);
    await after.close();
    await before.close();
  });
}
