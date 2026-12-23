import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:inspecttrail/src/typed_text.dart';

import 'phone_fixture.dart';

void main() {
  late PhoneDatabase database;
  late DownloadStore downloads;
  late InspectionStore inspections;
  late DeliveryStore deliveries;

  setUp(() {
    database = memoryDatabase();
    downloads = DownloadStore(database);
    inspections = InspectionStore(database, FakeDeviceKey());
    deliveries = DeliveryStore(database);
  });
  tearDown(() => database.close());

  Future<Work> work() => inspections.watchWork('ana').first;

  Future<String> finished(String equipment, {String note = ''}) async {
    final id = await inspections.start(equipment, 'ana', now);
    await inspections.saveAnswer(
      answer(id, 'v1-pin', value: failValue, note: note),
    );
    await inspections.saveAnswer(answer(id, 'v1-pressure', value: ' 12,5 '));
    await inspections.explainAbsence(id, 'Site is closed');
    await inspections.finish(id, now.add(const Duration(minutes: 9)));
    return id;
  }

  Future<void> markSent(String id, DateTime at) =>
      deliveries.markSent(id, at, receiptFor(id, const []));

  Future<Map<String, Object?>> documentOf(String id) async =>
      jsonDecode(utf8.decode((await inspections.sealed(id))!.document))
          as Map<String, Object?>;

  test('the document describes the inspection for the server', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final id = await finished('e1', note: ' Pino solto\u0000 🔧 ');

    expect(await documentOf(id), {
      'formatVersion': 3,
      'inspectionId': id,
      'assignmentId': 'a-e1',
      'correctionOf': null,
      'equipment': {
        'id': 'e1',
        'code': 'EQ-000001',
        'name': 'Fire extinguisher 1',
        'site': {'id': 's1', 'name': 'Harbor Warehouse'},
      },
      'checklist': {'versionId': 'v1', 'number': 1},
      'technicianId': 'ana',
      'deviceKeySha256': '${sha256.convert(utf8.encode('ana-1'))}',
      'startedAt': '2026-12-22T14:05:00.000Z',
      'finishedAt': '2026-12-22T14:14:00.000Z',
      'result': 'failed',
      'answers': [
        {
          'itemId': 'v1-pin',
          'prompt': 'Prompt v1-pin',
          'value': 'fail',
          'notApplicable': false,
          'note': 'Pino solto 🔧',
          'failed': true,
        },
        {
          'itemId': 'v1-pressure',
          'prompt': 'Prompt v1-pressure',
          'value': '12.5',
          'notApplicable': false,
          'note': '',
          'failed': false,
        },
      ],
      'siteSignature': null,
      'siteSignatureAbsence': 'Site is closed',
      'files': <Object?>[],
    });
  });

  test('a renamed equipment does not change a finished document', () async {
    await downloads.apply(phoneData(), now);
    final id = await finished('e1');
    final before = (await inspections.sealed(id))!.document;
    await downloads.apply(
      phoneData(
        equipment: [
          {...equipment(1), 'name': 'Renamed'},
        ],
      ),
      now,
    );
    expect((await inspections.sealed(id))!.document, before);
  });

  test('sent work leaves the list, and its assignment too', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final id = await finished('e1');
    expect(await deliveries.waiting('ana'), [id]);
    expect(await deliveries.waiting('bruno'), isEmpty);

    await markSent(id, now);

    expect(await deliveries.waiting('ana'), isEmpty);
    expect((await work()).isEmpty, isTrue);
    expect((await deliveries.watchSent('ana').first).single.code, 'EQ-000001');
    expect(await deliveries.watchSent('bruno').first, isEmpty);
  });

  test('an assignment that comes back after being sent appears', () async {
    final data = phoneData(assignments: [assignment('e1')]);
    await downloads.apply(data, now, version: '"v1"');
    final id = await finished('e1');
    await markSent(id, now);

    expect(await downloads.versionOf('ana'), isNull);
    await downloads.apply(data, now, version: '"v1"');
    expect((await work()).open.single.assignment?.id, 'a-e1');
  });

  test('a refused inspection stays with its reason until sent', () async {
    await downloads.apply(phoneData(assignments: [assignment('e1')]), now);
    final id = await finished('e1');
    await deliveries.markRefused(id, 'Not published.');

    expect(await deliveries.waiting('ana'), isEmpty);
    final refused = (await work()).refused.single;
    expect(refused.inspection?.refusal, 'Not published.');
    expect((await work()).open.single.assignment?.id, 'a-e1');
    expect((await work()).unsent, 1);

    await deliveries.tryAgain(id);
    expect(await deliveries.waiting('ana'), [id]);
    expect((await work()).waiting.single.inspection?.refusal, isNull);
    expect((await work()).open, isEmpty);
  });

  test('only old sent inspections are forgotten', () async {
    await downloads.apply(
      phoneData(equipment: [for (var i = 1; i <= 4; i++) equipment(i)]),
      now,
    );
    final old = await finished('e1');
    final recent = await finished('e2');
    final refused = await finished('e3');
    final waiting = await finished('e4');
    await markSent(old, now.subtract(const Duration(days: 8)));
    await markSent(recent, now.subtract(const Duration(days: 6)));
    await deliveries.markRefused(refused, 'Reason.');

    await deliveries.forgetSent(now.subtract(const Duration(days: 7)));

    final kept = await database.select(database.inspections).get();
    expect(kept.map((row) => row.id).toSet(), {recent, refused, waiting});
    final answers = await database.select(database.answers).get();
    expect(answers.map((row) => row.inspectionId), isNot(contains(old)));
  });

  test('the version of one person is dropped by the list of another', () async {
    await downloads.apply(phoneData(), now, version: '"ana"');
    expect(await downloads.versionOf('ana'), '"ana"');
    await downloads.apply(phoneData(technician: 'bruno'), now, version: '"b"');
    expect(await downloads.versionOf('ana'), isNull);
    expect(await downloads.versionOf('bruno'), '"b"');
  });

  group('typed text', () {
    String type(String text) => const TextLimit(10)
        .formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
          ),
        )
        .text;

    test('is cut without breaking an emoji', () {
      expect(type('123456789🔧'), '123456789');
      expect(type('12345678🔧'), '12345678🔧');
    });

    test('loses invisible characters and keeps lines', () {
      expect(type('a\u0000\u0007b\nc'), 'ab\nc');
      expect(readable('a\ud800b'), 'a\ufffdb');
    });
  });
}
