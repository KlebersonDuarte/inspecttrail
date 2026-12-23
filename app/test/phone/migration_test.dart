import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

import 'schema/schema.dart';

void main() {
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
    await verifier.migrateAndValidate(database, 2);

    final inspections = InspectionStore(database);
    final work = await inspections.watchWork('ana').first;
    expect(work.waiting.single.inspection?.id, 'done');
    expect(work.drafts.single.answers['i1']?.note, 'Stuck');

    final id = (await DeliveryStore(database).waiting('ana')).single;
    final document = await inspections.documentOf(id);
    expect(await inspections.documentOf(id), document);
    await database.close();
  });
}
