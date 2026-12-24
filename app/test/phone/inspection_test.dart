import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/phone/inspection/inspection_screen.dart';
import 'package:inspecttrail/src/phone/home_screen.dart';
import 'package:inspecttrail/src/phone/evidence/signature_screen.dart';
import 'package:inspecttrail/src/app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/phone/evidence/photo_camera.dart';
import 'package:inspecttrail/src/phone/evidence/signature_pad.dart';
import 'package:inspecttrail/src/phone/inspection/review_page.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/inspection_store.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:material_ui/material_ui.dart';

import '../contrast.dart';
import '../tap.dart';
import 'open_phone.dart';
import 'phone_fixture.dart';

void main() {
  Finder field(String label) => find.widgetWithText(TextField, label);
  Finder shelf(String label) => find.widgetWithText(FilledButton, label);

  Future<void> scrollReview(WidgetTester tester, Finder finder, double step) =>
      tester.scrollUntilVisible(
        finder,
        step,
        scrollable: find
            .descendant(
              of: find.byType(ReviewPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );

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
    expect(find.text('This failure needs a photo.'), findsOneWidget);
    await tap(tester, shelf('Next question'));

    await tap(tester, find.text('Not applicable to this equipment'));
    await tap(tester, shelf('Next question'));
    await tester.enterText(field('Answer'), 'SN-88');
    await tap(tester, shelf('Review answers'));

    expect(
      find.text(
        '1 question still needs an answer.\n1 failure still needs a photo.',
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(shelf('Finish and seal')).onPressed,
      isNull,
    );
    await tap(tester, find.text('Needs an answer'));
    await tester.enterText(field('Why does it not apply?'), 'No pin');
    await tap(tester, shelf('Next question'));
    await tap(tester, shelf('Review answers'));

    await tap(tester, find.text('Needs a photo'));
    await tap(tester, find.text('Take a photo'));
    await tap(tester, find.bySemanticsLabel('Take photo'));
    expect(find.text('1 of 5 photos'), findsOneWidget);
    await tap(tester, find.text('Done'));
    expect(find.text('This failure needs a photo.'), findsNothing);
    await tap(tester, find.bySemanticsLabel(RegExp('^Question 4')));
    await tap(tester, shelf('Review answers'));

    expect(find.text('1 item failed. Now the site signs.'), findsOneWidget);
    await tap(tester, shelf('Collect signature'));
    await tester.enterText(field('Full name'), 'Rosa Demo');
    await signWithFinger(tester);
    await tap(tester, shelf('Confirm signature'));
    expect(find.text('1 item failed. Ready to finish.'), findsOneWidget);
    await scrollReview(tester, find.text('Rosa Demo'), 200);
    await tap(tester, shelf('Finish and seal'));
    await scrollReview(tester, find.text('No. 000007'), -200);
    expect(find.text('No. 000007'), findsOneWidget);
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

  group('photos and signature', () {
    Future<PhoneDatabase> openQuestion(
      WidgetTester tester, {
      PhotoCameraBuilder? camera,
      FakeDeviceKey? key,
      Future<Uint8List> Function(Uint8List original, int turns)? preparation,
      Stream<int> turns = const Stream.empty(),
    }) async {
      final database = await openPhone(
        tester,
        photoCamera: camera,
        key: key,
        preparation: preparation,
        turns: turns,
      );
      await tester.scrollUntilVisible(find.text('Scan equipment'), 100);
      await tap(tester, shelf('Scan equipment'));
      await tap(tester, shelf('Type the code'));
      await tester.enterText(field('Number on the tag'), '4');
      await tap(tester, shelf('Find equipment'));
      await tap(tester, shelf('Start inspection'));
      await tap(tester, find.text('Fail'));
      return database;
    }

    Finder shutter() => find.bySemanticsLabel('Take photo');

    testWidgets('a hurried shutter takes one photo at a time', (tester) async {
      final camera = Completer<Uint8List>();
      var taken = 0;
      final database = await openQuestion(
        tester,
        camera: (onReady, overlay) => ReadyCamera(
          onReady: onReady,
          shutter: () {
            taken++;
            return camera.future;
          },
          child: overlay,
        ),
      );
      await tap(tester, find.text('Take a photo'));
      await tester.tap(shutter());
      await tester.pump();
      await tester.tap(shutter());
      await tester.pump();
      expect(taken, 1);

      camera.complete(photo);
      await tester.pumpAndSettle();
      expect(await database.select(database.evidenceFiles).get(), hasLength(1));
      for (var i = 0; i < 6; i++) {
        await tester.tap(shutter(), warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(find.text('5 photos, the limit'), findsOneWidget);
      expect(await database.select(database.evidenceFiles).get(), hasLength(5));

      await tap(tester, find.text('Done'));
      expect(
        find.text('5 photos is the limit for one question.'),
        findsOneWidget,
      );
      await tap(tester, find.bySemanticsLabel('Photo 2'));
      await tap(tester, find.text('Remove photo'));
      await tap(tester, find.text('Delete photo'));
      expect(await database.select(database.evidenceFiles).get(), hasLength(4));
      expect(find.text('Take another photo'), findsOneWidget);
    });

    testWidgets('a photo is turned the way the phone is held at the tap', (
      tester,
    ) async {
      final held = StreamController<int>.broadcast();
      addTearDown(held.close);
      final prepared = <int>[];
      final picture = Completer<Uint8List>();
      await openQuestion(
        tester,
        turns: held.stream,
        preparation: (original, turns) async {
          prepared.add(turns);
          return original;
        },
        camera: (onReady, overlay) => ReadyCamera(
          onReady: onReady,
          shutter: () =>
              prepared.isEmpty ? picture.future : Future.value(photo),
          child: overlay,
        ),
      );
      await tap(tester, find.text('Take a photo'));
      held.add(3);
      await tester.pumpAndSettle();
      await tester.tap(shutter());
      await tester.pump();
      held.add(0);
      await tester.pump();
      picture.complete(photo);
      await tester.pumpAndSettle();
      await tap(tester, shutter());

      expect(prepared, [3, 0]);
    });

    testWidgets('the camera stands upright and the other screens turn', (
      tester,
    ) async {
      final asked = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'SystemChrome.setPreferredOrientations') {
            asked.add(call.arguments);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await openQuestion(tester);
      tester.view.physicalSize = const Size(844, 390);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Take a photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(asked, [
        ['DeviceOrientation.portraitUp'],
      ]);
      expect(find.byType(ReadyCamera), findsNothing);

      tester.view.physicalSize = const Size(390, 844);
      await tester.pump();
      expect(find.byType(ReadyCamera), findsOneWidget);

      await tap(tester, find.text('Done'));
      expect(asked.last, isEmpty);
    });

    testWidgets('the keyboard stays closed after a photo', (tester) async {
      await openQuestion(tester);
      await tap(tester, find.text('Fail'));
      final note = field('What did you find?');
      await tester.ensureVisible(note);
      await tester.enterText(note, 'The pin is missing');
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      await tap(tester, find.text('Take a photo'));
      await tap(tester, shutter());
      await tap(tester, find.text('Done'));
      expect(find.text('The pin is missing'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    });

    testWidgets('a large screen that stays lying down opens the camera', (
      tester,
    ) async {
      await openQuestion(tester);
      tester.view.physicalSize = const Size(1180, 820);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Take a photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Take a photo'));
      await tester.pump();
      expect(find.byType(ReadyCamera), findsNothing);
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(find.byType(ReadyCamera), findsOneWidget);
      await tap(tester, shutter());
      expect(find.text('1 of 5 photos'), findsOneWidget);
    });

    testWidgets('a camera that fails says so and works again', (tester) async {
      var working = false;
      final database = await openQuestion(
        tester,
        camera: (onReady, overlay) => ReadyCamera(
          onReady: onReady,
          shutter: () async =>
              working ? photo : throw Exception('camera is busy'),
          child: overlay,
        ),
      );
      await tap(tester, find.text('Take a photo'));
      await tap(tester, shutter());
      expect(find.textContaining('The photo was not saved'), findsOneWidget);
      expect(await database.select(database.evidenceFiles).get(), isEmpty);

      working = true;
      await tap(tester, shutter());
      expect(find.text('1 of 5 photos'), findsOneWidget);
    });

    testWidgets('leaving waits for the photo that is being taken', (
      tester,
    ) async {
      final picture = Completer<Uint8List>();
      final database = await openQuestion(
        tester,
        camera: (onReady, overlay) => ReadyCamera(
          onReady: onReady,
          shutter: () => picture.future,
          child: overlay,
        ),
      );
      await tap(tester, find.text('Take a photo'));
      await tester.tap(shutter());
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(seconds: 1));
      expect(shutter(), findsOneWidget);

      picture.complete(photo);
      await tester.pumpAndSettle();
      expect(await database.select(database.evidenceFiles).get(), hasLength(1));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Take another photo'), findsOneWidget);
    });

    testWidgets('a camera that never answers gives the screen back', (
      tester,
    ) async {
      final picture = Completer<Uint8List>();
      final database = await openQuestion(
        tester,
        camera: (onReady, overlay) => ReadyCamera(
          onReady: onReady,
          shutter: () => picture.future,
          child: overlay,
        ),
      );
      await tap(tester, find.text('Take a photo'));
      await tester.tap(shutter());
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(find.textContaining('The photo was not saved'), findsOneWidget);

      picture.complete(photo);
      await tester.pumpAndSettle();
      expect(await database.select(database.evidenceFiles).get(), isEmpty);
      await tap(tester, find.text('Done'));
      expect(find.text('Take a photo'), findsOneWidget);
    });

    testWidgets('a closed camera takes no photo', (tester) async {
      await openQuestion(tester, camera: (_, overlay) => overlay);
      await tap(tester, find.text('Take a photo'));
      await tap(tester, shutter());
      expect(find.text('Keep people out of the photo'), findsOneWidget);
    });

    testWidgets('a signature needs a name and more than a dot', (tester) async {
      final database = await openQuestion(tester);
      await tap(tester, shelf('Review answers'));
      await tap(tester, shelf('Collect signature'));
      await tester.tap(find.byType(SignaturePad));
      await tap(tester, shelf('Confirm signature'));
      expect(find.text('Type the name of who signs.'), findsOneWidget);
      expect(find.text('Sign inside the paper with a finger.'), findsOneWidget);

      await tap(tester, find.text('Clear'));
      await signWithFinger(tester);
      expect(find.text('Sign inside the paper with a finger.'), findsNothing);
      await tester.enterText(field('Full name'), '  Rosa Demo ');
      await tap(tester, shelf('Confirm signature'));
      final signed = await database.select(database.inspections).getSingle();
      expect(signed.signerName, 'Rosa Demo');

      await tap(tester, find.byTooltip('Previous question'));
      await tap(tester, find.text('Pass'));
      expect(find.textContaining('The site needs to sign again'), findsOne);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, shelf('Review answers'));
      expect(shelf('Collect signature'), findsOneWidget);
    });

    for (final brightness in Brightness.values) {
      testWidgets('evidence is readable in the ${brightness.name} theme', (
        tester,
      ) async {
        tester.platformDispatcher
          ..platformBrightnessTestValue = brightness
          ..textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await openQuestion(tester);
        await tap(tester, find.text('Take a photo'));
        await tap(tester, shutter());
        await expectReadable(tester, 'camera');
        await tap(tester, find.text('Done'));
        await tester.ensureVisible(find.text('Take another photo'));
        await tester.pumpAndSettle();
        await expectReadable(tester, 'question with a photo');
        await tap(tester, shelf('Review answers'));
        await tap(tester, shelf('Collect signature'));
        await tap(tester, shelf('Confirm signature'));
        await expectReadable(tester, 'signature');
        await tester.ensureVisible(find.text('Nobody can sign'));
        await tester.pumpAndSettle();
        await expectReadable(tester, 'end of the signature');
      });
    }

    testWidgets('nobody to sign needs a reason', (tester) async {
      await openQuestion(tester);
      await tap(tester, shelf('Review answers'));
      await tap(tester, shelf('Collect signature'));
      await tap(tester, find.text('Nobody can sign'));
      await tap(tester, find.text('Save reason'));
      expect(find.text('Write the reason.'), findsOneWidget);
      await tester.enterText(field('Reason'), 'Closed for a holiday');
      await tap(tester, find.text('Save reason'));
      expect(find.text('Nobody signed. Closed for a holiday'), findsOneWidget);
      expect(shelf('Finish and seal'), findsOneWidget);
    });

    testWidgets('a phone that cannot seal keeps the inspection open', (
      tester,
    ) async {
      final key = FakeDeviceKey()..broken = true;
      final database = await openQuestion(tester, key: key);
      final store = InspectionStore(database, key);
      final id = (await database.select(database.inspections).getSingle()).id;
      await store.explainAbsence(id, 'Closed');
      await tap(tester, shelf('Review answers'));
      await tap(tester, shelf('Finish and seal'));
      expect(find.textContaining('could not seal'), findsOneWidget);

      key.broken = false;
      await tap(tester, shelf('Finish and seal'));
      expect(find.text('No. 000007'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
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
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(shelf('Next question'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(shelf('Next question'));
    await tester.pumpAndSettle();
    expect(find.text('Question 3 of 4'), findsOneWidget);

    await tap(tester, shelf('Next question'));
    expect(find.text('Question 4 of 4'), findsOneWidget);
  });

  testWidgets('a habitual tap after an automatic turn skips no question', (
    tester,
  ) async {
    await openPhone(tester, animations: true);
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));

    await tester.tap(find.text('Pass'));
    await tester.pump(const Duration(milliseconds: 570));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Question 2 of 4'), findsOneWidget);
    await tester.tap(shelf('Next question'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Question 2 of 4'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tap(tester, shelf('Next question'));
    expect(find.text('Question 3 of 4'), findsOneWidget);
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

  group('answers of an earlier assignment', () {
    Future<(PhoneDatabase, String)> openOldDraft(
      WidgetTester tester, {
      Size size = const Size(390, 844),
    }) async {
      final database = await openPhone(tester, size: size);
      await tester.pumpWidget(const SizedBox());
      final store = InspectionStore(database, FakeDeviceKey());
      final id = await store.start(
        'e1',
        't1',
        now.subtract(const Duration(days: 400)),
      );
      await store.saveAnswer(answer(id, 'c1-v1-0', value: failValue));
      await database.customStatement(
        "UPDATE inspections SET assignment_id = 'long-ago' WHERE id = ?",
        [id],
      );
      await openPhone(tester, database: database, size: size);
      expect(
        find.textContaining('2025 for an earlier assignment'),
        findsOneWidget,
      );
      await tap(tester, find.text('EQ-000001'));
      if (find.text('Continue inspection').evaluate().isNotEmpty) {
        await tap(tester, shelf('Continue inspection'));
      }
      final heading = find.text('These answers are from an earlier assignment');
      await tester.scrollUntilVisible(
        heading,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      return (database, id);
    }

    testWidgets('are used only when the technician says so', (tester) async {
      final (database, id) = await openOldDraft(tester);
      await tap(tester, find.text('Continue with these answers'));

      expect(find.textContaining('Question'), findsWidgets);
      final kept = await database.select(database.inspections).getSingle();
      expect(kept.id, id);
      expect(kept.assignmentId, isNot('long-ago'));
      expect((await saved(database))['c1-v1-0']?.value, failValue);
    });

    testWidgets('leave after a confirmation', (tester) async {
      final (database, id) = await openOldDraft(tester);
      await tap(tester, shelf('Start again'));
      await tap(tester, find.text('Keep inspecting'));
      expect(await saved(database), isNotEmpty);

      await tap(tester, shelf('Start again'));
      await tap(tester, find.text('Discard answers'));
      expect(find.text('Question 1 of 4'), findsOneWidget);
      expect(await saved(database), isEmpty);
      final fresh = await database.select(database.inspections).getSingle();
      expect(fresh.id, isNot(id));
    });

    testWidgets('are explained with readable text', (tester) async {
      await openOldDraft(tester, size: const Size(390, 700));
      await expectReadableWhileScrolling(tester, 'old draft');
    });

    testWidgets('are explained on a small phone with large text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await openOldDraft(tester, size: const Size(320, 568));
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('leaving waits for the signature that is being saved', (
    tester,
  ) async {
    final picture = Completer<Uint8List>();
    final database = await openPhone(tester, signing: () => picture.future);
    final store = InspectionStore(database, FakeDeviceKey());
    final id = await store.start('e4', 't1', now);
    await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(HomeScreen)))
        .read(routerProvider)
        .go('/inspection/$id/signature');
    await tester.pumpAndSettle();
    await tester.enterText(field('Full name'), 'Rosa Demo');
    await signWithFinger(tester);
    await tester.tap(shelf('Confirm signature'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(shelf('Confirm signature'), findsOneWidget);

    picture.complete(signature);
    await tester.pumpAndSettle();
    expect(find.byType(InspectionScreen), findsOneWidget);
    expect(find.byType(SignatureScreen), findsNothing);
  });

  testWidgets('equipment finished today says so and can be inspected again', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await tester.pumpWidget(const SizedBox());
    final store = InspectionStore(database, FakeDeviceKey());
    final id = await store.start('e4', 't1', now);
    await store.saveAnswer(answer(id, 'c2-v1-0', value: passValue));
    await store.explainAbsence(id, 'Closed');
    await store.finish(id, now);
    await openPhone(
      tester,
      database: database,
      server: (_) => throw http.ClientException('offline'),
    );
    await tester.scrollUntilVisible(find.text('Scan equipment'), 100);
    await tap(tester, shelf('Scan equipment'));
    await tap(tester, shelf('Type the code'));
    await tester.enterText(field('Number on the tag'), '4');
    await tap(tester, shelf('Find equipment'));

    expect(find.textContaining('It is waiting to be sent'), findsOneWidget);
    expect(find.text('Start inspection'), findsNothing);
    await tap(tester, shelf('See the finished inspection'));
    expect(find.text('What to check'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Inspect again'));
    expect(find.text('Question 1 of 1'), findsOneWidget);
  });

  testWidgets('a note left on an optional question is explained', (
    tester,
  ) async {
    final database = await openPhone(tester);
    await database.customStatement(
      "UPDATE checklist_items SET required = 0 WHERE id = 'c1-v1-3'",
    );
    await tap(tester, find.text('EQ-000001'));
    await tap(tester, shelf('Start inspection'));
    for (var i = 0; i < 3; i++) {
      await tap(tester, shelf('Next question'));
    }
    await tap(tester, find.text('Not applicable to this equipment'));
    await tester.enterText(field('Why does it not apply?'), 'Painted plate');
    await tap(tester, find.text('Not applicable to this equipment'));
    await tester.pumpAndSettle();
    expect(
      find.text('Answer the question or remove this note.'),
      findsOneWidget,
    );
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
      await tester.enterText(field('Reading'), '9');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Take a photo'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tap(tester, find.bySemanticsLabel('Take photo'));
      expect(tester.takeException(), isNull, reason: 'camera');
      await tap(tester, find.text('Done'));
      expect(tester.takeException(), isNull, reason: 'photo of a question');
      await tap(tester, find.bySemanticsLabel('Photo 1'));
      await tap(tester, find.text('Remove photo'));
      expect(tester.takeException(), isNull, reason: 'open photo');
      await tap(tester, find.text('Keep photo'));
      await tap(tester, shelf('Next question'));
      await tap(tester, find.text('Not applicable to this equipment'));
      await tap(tester, shelf('Next question'));
      await tap(tester, shelf('Review answers'));
      expect(tester.takeException(), isNull, reason: 'review');

      final store = InspectionStore(database, FakeDeviceKey());
      final id =
          (await store.watchWork('t1').first).drafts.single.inspection!.id;
      for (final item in ['c1-v1-0', 'c1-v1-2', 'c1-v1-3']) {
        await store.saveAnswer(answer(id, item, value: passValue));
      }
      await tester.pumpAndSettle();
      await tap(tester, shelf('Collect signature'));
      await tap(tester, shelf('Confirm signature'));
      expect(tester.takeException(), isNull, reason: 'signature');
      await tap(tester, find.text('Nobody can sign'));
      await tester.enterText(field('Reason'), 'The site is closed today');
      expect(tester.takeException(), isNull, reason: 'reason');
      await tap(tester, find.text('Save reason'));
      await tap(tester, shelf('Finish and seal'));
      expect(tester.takeException(), isNull, reason: 'finished');
      await tap(tester, shelf('Back to my inspections'));
      expect(tester.takeException(), isNull, reason: 'home at the end');
    });
  }
}
