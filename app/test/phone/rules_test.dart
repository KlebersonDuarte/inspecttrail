import 'package:flutter_test/flutter_test.dart';
import 'package:inspecttrail/src/item_kind.dart';
import 'package:inspecttrail/src/phone/inspection/rules.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';

import 'phone_fixture.dart';

void main() {
  ChecklistItem item(
    ItemKind kind, {
    double? minimum,
    double? maximum,
    bool required = true,
    String id = 'i1',
  }) => ChecklistItem(
    id: id,
    versionId: 'v1',
    position: 0,
    prompt: 'Prompt',
    kind: kind,
    required: required,
    minimum: minimum,
    maximum: maximum,
    photoOnFailure: false,
    critical: false,
  );

  Outcome reading(String typed, {double? minimum, double? maximum}) => judge(
    item(ItemKind.number, minimum: minimum, maximum: maximum),
    answer('x', 'i1', value: typed),
  );

  test('limits belong to the accepted range', () {
    expect(reading('10', minimum: 10, maximum: 14), Outcome.passed);
    expect(reading('14', minimum: 10, maximum: 14), Outcome.passed);
    expect(reading('9.999', minimum: 10, maximum: 14), Outcome.failed);
    expect(reading('14.001', minimum: 10, maximum: 14), Outcome.failed);
    expect(reading('-3', maximum: 60), Outcome.passed);
    expect(reading('61', maximum: 60), Outcome.failed);
    expect(reading('0', minimum: 0.5), Outcome.failed);
    expect(reading('123456'), Outcome.passed);
  });

  test('a comma is a decimal separator', () {
    expect(reading('8,5', minimum: 8.5, maximum: 9.5), Outcome.passed);
    expect(parseReading(' 8,45 '), 8.45);
  });

  test('an incomplete or impossible number is not an answer', () {
    for (final typed in ['', '-', '8.', '1.2345', '1,2,3', '1e5', 'abc']) {
      expect(reading(typed), Outcome.unanswered, reason: typed);
    }
  });

  test('not applicable needs a note and is not a failure', () {
    final check = item(ItemKind.passFail);
    expect(
      judge(check, answer('x', 'i1', notApplicable: true, note: ' ')),
      Outcome.unanswered,
    );
    final skipped = answer(
      'x',
      'i1',
      value: failValue,
      notApplicable: true,
      note: 'No hose on this model',
    );
    expect(judge(check, skipped), Outcome.notApplicable);
    expect(
      Assessment([check], {'i1': skipped}).result,
      InspectionResult.passed,
    );
  });

  test('one failure fails the inspection', () {
    final items = [
      item(ItemKind.passFail),
      item(ItemKind.number, id: 'i2', maximum: 5),
    ];
    final assessment = Assessment(items, {
      'i1': answer('x', 'i1', value: passValue),
      'i2': answer('x', 'i2', value: '6'),
    });
    expect(assessment.isComplete, isTrue);
    expect(assessment.failures, 1);
    expect(assessment.result, InspectionResult.failed);
  });

  test('an optional item can stay empty but not half answered', () {
    final optional = item(ItemKind.number, required: false);
    expect(Assessment([optional], {}).isComplete, isTrue);
    expect(
      Assessment(
        [optional],
        {'i1': answer('x', 'i1', value: '12.')},
      ).unanswered,
      [optional],
    );
    expect(
      Assessment(
        [optional],
        {'i1': answer('x', 'i1', notApplicable: true)},
      ).isComplete,
      isFalse,
    );
    expect(
      Assessment(
        [optional],
        {'i1': answer('x', 'i1', note: 'Gauge is broken')},
      ).unanswered,
      [optional],
    );
  });
}
