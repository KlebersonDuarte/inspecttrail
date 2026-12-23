import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/inspection/document.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/delivery_store.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_data.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

import 'phone_fixture.dart';

void main() {
  late PhoneDatabase database;
  late FakeDeviceKey key;
  late InspectionStore store;
  late String draft;

  setUp(() async {
    database = memoryDatabase();
    key = FakeDeviceKey();
    store = InspectionStore(database, key);
    await DownloadStore(database).apply(
      phoneData(
        checklists: [
          checklist(
            items: [
              item('door', photoOnFailure: true),
              for (var i = 0; i < 9; i++) item('extra$i', required: false),
            ],
          ),
        ],
      ),
      now,
    );
    draft = await store.start('e1', 'ana', now);
  });
  tearDown(() => database.close());

  Future<WorkItem> work() async =>
      (await store.watchInspection(draft, 'ana').first)!;
  Future<int> contents() async =>
      (await database.select(database.evidenceContents).get()).length;
  Future<bool> addPhoto([String item = 'door']) =>
      store.addPhoto(draft, item, photo, now);

  test('a failure that needs a photo only finishes with one', () async {
    await store.saveAnswer(answer(draft, 'door', value: failValue));
    await store.explainAbsence(draft, 'Closed');
    expect((await work()).assessment.withoutPhoto, hasLength(1));
    await expectLater(store.finish(draft, now), throwsStateError);

    await addPhoto();
    expect((await work()).assessment.isComplete, isTrue);
    await store.finish(draft, now);
  });

  test('a photo of a question without an answer asks for the answer', () async {
    await store.saveAnswer(answer(draft, 'door', value: passValue));
    expect((await work()).assessment.isComplete, isTrue);
    await addPhoto('extra1');
    expect((await work()).assessment.unanswered.single.id, 'extra1');

    await store.removePhoto(draft, (await work()).photosOf('extra1').single.id);
    expect((await work()).assessment.isComplete, isTrue);
    expect(await contents(), 0);
  });

  test('photos have a limit for each question and for all', () async {
    for (var i = 0; i < 8; i++) {
      for (var photo = 0; photo < maximumPhotosOfItem; photo++) {
        await addPhoto('extra$i');
      }
      await expectLater(
        addPhoto('extra$i'),
        throwsA(isA<PhotoLimitException>()),
      );
    }
    await expectLater(addPhoto(), throwsA(isA<PhotoLimitException>()));
    expect(await contents(), maximumPhotos);
  });

  test('a changed inspection loses the signature given to it', () async {
    final passed = answer(draft, 'door', value: passValue);
    await store.saveAnswer(passed);
    Future<void> sign() => store.sign(draft, 'Rosa', signature, now);

    await sign();
    expect(await store.saveAnswer(passed), isFalse);
    expect((await work()).isSigned, isTrue);

    expect(
      await store.saveAnswer(answer(draft, 'door', value: failValue)),
      isTrue,
    );
    expect((await work()).isSigned, isFalse);
    await sign();
    expect(await addPhoto(), isTrue);
    await sign();
    final taken = (await work()).photosOf('door').single;
    expect(await store.removePhoto(draft, taken.id), isTrue);
    expect((await work()).files, isEmpty);
    expect(await contents(), 0);
  });

  test('a reason and a signature replace each other', () async {
    await store.sign(draft, 'Rosa', signature, now);
    await store.sign(draft, 'Rita', signature, now);
    expect((await work()).files, hasLength(1));
    await store.explainAbsence(draft, 'Closed');
    expect((await work()).files, isEmpty);
    expect((await work()).inspection?.signerName, isNull);
    await store.sign(draft, 'Rosa', signature, now);
    expect((await work()).inspection?.signatureAbsence, isNull);
  });

  test('the seal covers the answers, the photos and the key', () async {
    await store.saveAnswer(answer(draft, 'door', value: failValue));
    await addPhoto();
    await store.sign(draft, 'Rosa Demo', signature, now);
    await store.finish(draft, now);

    final sealed = (await store.sealed(draft))!;
    expect(sealed.seal, FakeDeviceKey.seal(sealed.deviceKey, sealed.document));
    final document =
        jsonDecode(utf8.decode(sealed.document)) as Map<String, Object?>;
    final files = (await work()).files;
    expect(document['deviceKeySha256'], fingerprint(sealed.deviceKey));
    expect(document['siteSignature'], {
      'name': 'Rosa Demo',
      'fileId': files.last.id,
    });
    expect(document['siteSignatureAbsence'], isNull);
    expect(document['files'], [
      {
        'id': files.first.id,
        'itemId': 'door',
        'kind': 'photo',
        'type': 'image/jpeg',
        'size': photo.length,
        'sha256': fingerprint(photo),
      },
      {
        'id': files.last.id,
        'itemId': null,
        'kind': 'site_signature',
        'type': 'image/png',
        'size': signature.length,
        'sha256': fingerprint(signature),
      },
    ]);
    await expectLater(addPhoto(), throwsStateError);
    await expectLater(
      store.removePhoto(draft, files.first.id),
      throwsStateError,
    );
    await expectLater(
      store.sign(draft, 'Other', signature, now),
      throwsStateError,
    );
  });

  test('a phone that cannot seal keeps the draft', () async {
    await store.saveAnswer(answer(draft, 'door', value: passValue));
    await store.explainAbsence(draft, 'Closed');
    key.broken = true;
    await expectLater(store.finish(draft, now), throwsException);
    expect((await work()).inspection?.finishedAt, isNull);
    expect((await work()).inspection?.document, isNull);

    key.broken = false;
    await store.finish(draft, now);
    final before = (await store.sealed(draft))!;
    key.version = 2;
    expect((await store.sealed(draft))!.deviceKey, before.deviceKey);
  });

  test('a full phone refuses the photo and keeps the rest', () async {
    await store.saveAnswer(answer(draft, 'door', value: failValue));
    await addPhoto();
    final size = await database.customSelect('PRAGMA page_count').getSingle();
    await database.customStatement(
      'PRAGMA max_page_count = ${size.read<int>('page_count') + 4}',
    );

    await expectLater(addPhoto(), throwsException);
    expect((await work()).files, hasLength(1));
    expect(await contents(), 1);

    await store.explainAbsence(draft, 'Closed');
    await store.finish(draft, now);
    expect((await work()).inspection?.seal, isNotNull);
  });

  test('photos leave after the receipt, which stays', () async {
    await store.saveAnswer(answer(draft, 'door', value: passValue));
    await addPhoto();
    await store.sign(draft, 'Rosa', signature, now);
    await store.finish(draft, now);
    expect(await contents(), 2);

    final deliveries = DeliveryStore(database);
    final document = (await store.sealed(draft))!.document;
    await deliveries.markSent(draft, now, receiptFor(draft, document));
    expect(await contents(), 0);
    expect((await work()).files, hasLength(2));
    expect((await work()).receipt, 7);

    await deliveries.forgetSent(now.add(const Duration(days: 8)));
    expect(await database.select(database.evidenceFiles).get(), isEmpty);
    expect(await database.select(database.receipts).get(), hasLength(1));
  });

  test('discarding deletes the photos', () async {
    await addPhoto();
    await store.sign(draft, 'Rosa', signature, now);
    await store.discard(draft);
    expect(await contents(), 0);
    expect(await database.select(database.evidenceFiles).get(), isEmpty);
  });
}
