import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

import 'phone_fixture.dart';
import 'schema/schema.dart';

void main() {
  const catalog = '''
    INSERT INTO sites VALUES ('s1', 'Harbor', 'Dock B');
    INSERT INTO equipment VALUES ('e1', 'EQ-000001', 'Panel', 's1', 'c1', 1);
    INSERT INTO checklist_versions VALUES ('v1', 'c1', 'Panel', 1, 1);
  ''';

  test('an interrupted update starts again and loses nothing', () async {
    var step = 0;
    for (var finished = false; !finished; step++) {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(1);
      schema.rawDatabase.execute('''
        $catalog
        INSERT INTO inspections VALUES
          ('draft', 'ana', 'e1', 'v1', NULL, '2025-12-22T14:16:40.000Z', NULL, NULL);
      ''');
      var command = 0;
      final stopping = FailingStatements(
        (sql) => !sql.contains('foreign_keys') && command++ == step,
      );
      final interrupted = PhoneDatabase(
        schema.newConnection().interceptWith(stopping),
      );
      try {
        await interrupted.customSelect('SELECT 1').get();
        finished = command <= step;
      } on Exception {
        finished = false;
      }
      await interrupted.close();

      final database = PhoneDatabase(schema.newConnection());
      await verifier.migrateAndValidate(database, 4);
      final kept = await database.select(database.inspections).get();
      expect(kept.single.id, 'draft', reason: 'stopped at command $step');
      await database.close();
    }
    expect(step, greaterThan(12));
  });

  test('an interrupted creation starts again', () async {
    final folder = Directory.systemTemp.createTempSync('inspecttrail');
    addTearDown(() => folder.deleteSync(recursive: true));
    for (final step in [0, 1, 6, 12]) {
      final file = File('${folder.path}/phone-$step.db');
      var command = 0;
      final interrupted = PhoneDatabase(
        NativeDatabase(file)
            .interceptWith(FailingStatements((_) => command++ == step)),
      );
      await expectLater(
        interrupted.select(interrupted.sites).get(),
        throwsException,
      );
      await interrupted.close();

      final database = PhoneDatabase(NativeDatabase(file));
      expect(await database.select(database.sites).get(), isEmpty);
      await database.close();
    }
  });

  test('a failure finished without its photo goes back to be done', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute('''
      $catalog
      INSERT INTO checklist_items VALUES
        ('i1', 'v1', 0, 'Door closes', 'passFail', 1, NULL, NULL, NULL, 1, 0);
      INSERT INTO inspections (id, technician_id, equipment_id, version_id,
          started_at, finished_at, result, delivery)
        VALUES ('done', 'ana', 'e1', 'v1', '2025-12-22T14:05:00.000Z',
          '2025-12-22T14:15:00.000Z', 'failed', 'waiting');
      INSERT INTO answers VALUES ('done', 'i1', 'fail', 'Bent', 0);
    ''');
    final database = PhoneDatabase(schema.newConnection());
    final store = InspectionStore(database, FakeDeviceKey());

    final other = await store.start('e1', 'ana', now);
    expect(await store.sealed('done'), isNotNull);
    await DeliveryStore(database).markRefused('done', 'A photo is missing.');
    await store.discard(other);
    await DeliveryStore(database).tryAgain('done');
    expect(await store.sealed('done'), isNull);

    final draft = (await store.watchWork('ana').first).drafts.single;
    expect(draft.inspection?.document, isNull);
    expect(draft.answers['i1']?.note, 'Bent');
    await store.addPhoto('done', 'i1', photo, now);
    await store.sign('done', 'Rosa', signature, now);
    await store.finish('done', now);
    expect(await store.sealed('done'), isNotNull);
    await database.close();
  });

  test('the list is asked again after the update', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute('''
      $catalog
      CREATE UNIQUE INDEX one_draft_per_equipment
        ON inspections (technician_id, equipment_id) WHERE finished_at IS NULL;
      INSERT INTO assignments VALUES ('a1', 'e1', 'ana', '2026-12-22');
      INSERT INTO inspections (id, technician_id, equipment_id, version_id,
          assignment_id, started_at)
        VALUES ('draft', 'ana', 'e1', 'v1', 'a1', '2026-12-22T14:05:00.000Z');
      INSERT INTO downloads VALUES
        ('ana', '2026-12-22T14:00:00.000Z', '"same"');
    ''');
    final database = PhoneDatabase(schema.newConnection());
    await verifier.migrateAndValidate(database, 4);
    expect(await DownloadStore(database).versionOf('ana'), isNull);

    await DownloadStore(database).apply(
      phoneData(
        checklists: [
          checklist(items: [item('i1')]),
        ],
        assignments: [assignment('e1', id: 'a1')],
        corrections: [correction('e1')],
      ),
      now,
    );
    final store = InspectionStore(database, FakeDeviceKey());
    await store.start('e1', 'ana', now, assignmentId: 'c-e1');
    final drafts = (await store.watchWork('ana').first).drafts;
    expect(drafts.map((item) => item.assignment?.id), {'a1', 'c-e1'});
    await database.close();
  });

  test('work saved by the first version is kept and can be sent', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase.execute('''
      INSERT INTO sites VALUES ('s1', 'Harbor', 'Dock B');
      INSERT INTO equipment VALUES ('e1', 'EQ-000001', 'Panel', 's1', 'c1', 1);
      INSERT INTO checklist_versions VALUES ('v1', 'c1', 'Panel', 1, 1);
      INSERT INTO checklist_items VALUES
        ('i1', 'v1', 0, 'Door closes', 'passFail', 1, NULL, NULL, NULL, 0, 0);
      INSERT INTO inspections VALUES
        ('done', 'ana', 'e1', 'v1', NULL, '2025-12-22T14:05:00.000Z', '2025-12-22T14:15:00.000Z', 'passed'),
        ('draft', 'ana', 'e1', 'v1', NULL, '2025-12-22T14:16:40.000Z', NULL, NULL);
      INSERT INTO answers VALUES ('done', 'i1', 'pass', '', 0),
        ('draft', 'i1', 'fail', 'Stuck', 0);
      INSERT INTO downloads VALUES ('ana', '2025-12-22T14:00:00.000Z');
    ''');

    final database = PhoneDatabase(schema.newConnection());
    await verifier.migrateAndValidate(database, 4);

    final inspections = InspectionStore(database, FakeDeviceKey());
    final work = await inspections.watchWork('ana').first;
    expect(work.waiting.single.inspection?.id, 'done');
    expect(work.drafts.single.answers['i1']?.note, 'Stuck');

    final id = (await DeliveryStore(database).waiting('ana')).single;
    final sealed = (await inspections.sealed(id))!;
    expect((await inspections.sealed(id))!.document, sealed.document);
    await database.close();
  });

  test('work finished before the seal existed is sealed to be sent', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(2);
    schema.rawDatabase.execute('''
      INSERT INTO sites VALUES ('s1', 'Harbor', 'Dock B');
      INSERT INTO equipment VALUES ('e1', 'EQ-000001', 'Panel', 's1', 'c1', 1);
      INSERT INTO checklist_versions VALUES ('v1', 'c1', 'Panel', 1, 1);
      INSERT INTO checklist_items VALUES
        ('i1', 'v1', 0, 'Door closes', 'passFail', 1, NULL, NULL, NULL, 0, 0);
      INSERT INTO inspections (id, technician_id, equipment_id, version_id,
          started_at, finished_at, result, delivery, document)
        VALUES ('done', 'ana', 'e1', 'v1', '2025-12-22T14:05:00.000Z',
          '2025-12-22T14:15:00.000Z', 'passed', 'waiting', X'7B7D');
      INSERT INTO answers VALUES ('done', 'i1', 'pass', '', 0);
    ''');

    final database = PhoneDatabase(schema.newConnection());
    await verifier.migrateAndValidate(database, 4);
    final sealed = (await InspectionStore(
      database,
      FakeDeviceKey(),
    ).sealed('done'))!;
    final document =
        jsonDecode(utf8.decode(sealed.document)) as Map<String, Object?>;

    expect(document['formatVersion'], 3);
    expect(
      document['siteSignatureAbsence'],
      'Finished before this app collected signatures.',
    );
    expect(sealed.seal, FakeDeviceKey.seal(sealed.deviceKey, sealed.document));
    await database.close();
  });
}
