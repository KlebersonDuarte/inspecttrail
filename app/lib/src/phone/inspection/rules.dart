import '../../item_kind.dart';
import '../store/phone_database.dart';

enum Outcome { unanswered, passed, failed, notApplicable }

const passValue = 'pass';
const failValue = 'fail';

final _number = RegExp(r'^-?\d{1,9}(\.\d{1,3})?$');

/// Accepts a comma, which is the decimal separator on many keyboards.
double? parseReading(String typed) {
  final text = typed.trim().replaceAll(',', '.');
  return _number.hasMatch(text) ? double.parse(text) : null;
}

Outcome judge(ChecklistItem item, Answer? answer) {
  if (answer == null) return Outcome.unanswered;
  if (answer.notApplicable) {
    return answer.note.trim().isEmpty
        ? Outcome.unanswered
        : Outcome.notApplicable;
  }
  return switch (item.kind) {
    ItemKind.passFail => switch (answer.value) {
      passValue => Outcome.passed,
      failValue => Outcome.failed,
      _ => Outcome.unanswered,
    },
    ItemKind.number => switch (parseReading(answer.value)) {
      null => Outcome.unanswered,
      final reading =>
        reading < (item.minimum ?? reading) ||
                reading > (item.maximum ?? reading)
            ? Outcome.failed
            : Outcome.passed,
    },
    ItemKind.text =>
      answer.value.trim().isEmpty ? Outcome.unanswered : Outcome.passed,
  };
}

class Assessment {
  Assessment(this.items, Map<String, Answer> answers)
    : outcomes = [for (final item in items) judge(item, answers[item.id])],
      unfinished = [
        for (final item in items)
          if (_isUnfinished(item, answers[item.id])) item,
      ];

  final List<ChecklistItem> items;
  final List<Outcome> outcomes;

  /// Required items without an answer, and optional items left half answered.
  final List<ChecklistItem> unfinished;

  int get answered =>
      outcomes.where((outcome) => outcome != Outcome.unanswered).length;

  int get failures =>
      outcomes.where((outcome) => outcome == Outcome.failed).length;

  bool get isComplete => unfinished.isEmpty;

  InspectionResult get result =>
      failures > 0 ? InspectionResult.failed : InspectionResult.passed;

  static bool _isUnfinished(ChecklistItem item, Answer? answer) {
    if (judge(item, answer) != Outcome.unanswered) return false;
    return item.required ||
        (answer != null &&
            (answer.notApplicable || answer.value.trim().isNotEmpty));
  }
}
