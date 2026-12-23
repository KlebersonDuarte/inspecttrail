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
  Assessment(
    this.items,
    Map<String, Answer> answers, [
    Set<String> photographed = const {},
  ]) : outcomes = [for (final item in items) judge(item, answers[item.id])],
       withoutPhoto = [
         for (final item in items)
           if (item.photoOnFailure &&
               !photographed.contains(item.id) &&
               judge(item, answers[item.id]) == Outcome.failed)
             item,
       ],
       unanswered = [
         for (final item in items)
           if (_isUnanswered(
             item,
             answers[item.id],
             photographed: photographed.contains(item.id),
           ))
             item,
       ];

  final List<ChecklistItem> items;
  final List<Outcome> outcomes;

  /// Required items without an answer, and optional items left half answered.
  final List<ChecklistItem> unanswered;

  /// Failed items that only count with a photo.
  final List<ChecklistItem> withoutPhoto;

  int get answered =>
      outcomes.where((outcome) => outcome != Outcome.unanswered).length;

  int get failures =>
      outcomes.where((outcome) => outcome == Outcome.failed).length;

  bool get isComplete => unanswered.isEmpty && withoutPhoto.isEmpty;

  InspectionResult get result =>
      failures > 0 ? InspectionResult.failed : InspectionResult.passed;

  static bool _isUnanswered(
    ChecklistItem item,
    Answer? answer, {
    required bool photographed,
  }) {
    if (judge(item, answer) != Outcome.unanswered) return false;
    return item.required ||
        photographed ||
        (answer != null &&
            (answer.notApplicable ||
                answer.value.trim().isNotEmpty ||
                answer.note.trim().isNotEmpty));
  }
}
