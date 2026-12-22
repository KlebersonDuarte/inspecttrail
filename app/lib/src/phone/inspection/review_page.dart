import 'package:material_ui/material_ui.dart';

import '../../dates.dart';
import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/stamp.dart';
import '../../design/theme.dart';
import '../../item_kind.dart';
import '../equipment_label.dart';
import '../store/inspection_store.dart';
import '../store/phone_database.dart';
import 'rules.dart';

/// The whole inspection on one tag, before and after it is finished.
class ReviewPage extends StatelessWidget {
  const ReviewPage({
    required this.work,
    required this.today,
    this.onSelect,
    this.slams = false,
    super.key,
  });

  final WorkItem work;
  final DateTime today;
  final ValueChanged<int>? onSelect;
  final bool slams;

  @override
  Widget build(BuildContext context) {
    final assessment = work.assessment;
    final result = work.inspection!.result;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: LargeTag(
              work: work,
              children: [
                Text(
                  '${assessment.answered} of ${work.items.length} answered',
                  style: archivo(19, weight: 780, height: 1.2),
                ),
                const SizedBox(height: 6),
                AnswerHoles(outcomes: assessment.outcomes),
                const SizedBox(height: 14),
                if (result != null) ...[
                  Revealing(
                    alignment: Alignment.topLeft,
                    child: _DeliveryNote(
                      inspection: work.inspection!,
                      today: today,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Stamp(
                      label: result == InspectionResult.failed
                          ? 'Failed'
                          : 'Passed',
                      color: result == InspectionResult.failed
                          ? Palette.light.stamp
                          : Palette.light.pass,
                      size: 32,
                      slams: slams,
                    ),
                  ),
                ] else
                  Text(
                    _forecast(assessment),
                    style: archivo(16.5, weight: 600, height: 1.3),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 26),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _Answers(work: work, onSelect: onSelect),
          ),
        ),
      ],
    );
  }

  static String _forecast(Assessment assessment) {
    if (!assessment.isComplete) {
      final missing = assessment.unfinished.length;
      return missing == 1
          ? '1 question still needs an answer.'
          : '$missing questions still need an answer.';
    }
    return switch (assessment.failures) {
      0 => 'Ready to finish. Nothing failed.',
      1 => 'Ready to finish. 1 item failed.',
      final failures => 'Ready to finish. $failures items failed.',
    };
  }
}

class _DeliveryNote extends StatelessWidget {
  const _DeliveryNote({required this.inspection, required this.today});

  final Inspection inspection;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final style = archivo(16.5, weight: 600, height: 1.3);
    return SizedBox(
      width: double.infinity,
      child: Semantics(
        liveRegion: true,
        child: switch (inspection.delivery) {
          Delivery.waiting => Text(
            'Kept on this phone, waiting to be sent.',
            style: style,
          ),
          Delivery.sent => Text(
            'Sent ${clockTime(today, inspection.sentAt!.toLocal())}. '
            'Your supervisor can see it.',
            style: style,
          ),
          Delivery.refused => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                'The server did not accept this inspection.',
                style: style.copyWith(color: const Color(0xFF8E1A0C)),
              ),
              Text(
                '${inspection.refusal} It stays on this phone. '
                'Show it to your supervisor.',
                style: archivo(15.5, height: 1.35),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _Answers extends StatelessWidget {
  const _Answers({required this.work, required this.onSelect});

  final WorkItem work;
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final assessment = work.assessment;
    return Material(
      color: palette.sheet,
      elevation: 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, item) in work.items.indexed) ...[
            if (index > 0) const Divider(),
            Arriving(
              index: index,
              child: _AnswerLine(
                number: index + 1,
                item: item,
                answer: work.answers[item.id],
                outcome: assessment.outcomes[index],
                missing: assessment.unfinished.contains(item),
                onTap: onSelect == null ? null : () => onSelect!(index),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({
    required this.number,
    required this.item,
    required this.answer,
    required this.outcome,
    required this.missing,
    required this.onTap,
  });

  final int number;
  final ChecklistItem item;
  final Answer? answer;
  final Outcome outcome;
  final bool missing;
  final VoidCallback? onTap;

  String get _result {
    final value = answer?.value.trim() ?? '';
    final unit = item.unit == null ? '' : ' ${item.unit}';
    return switch (outcome) {
      Outcome.unanswered => missing ? 'Needs an answer' : 'Left empty',
      Outcome.notApplicable => 'Not applicable',
      Outcome.passed => switch (item.kind) {
        ItemKind.passFail => 'Pass',
        ItemKind.number => '$value$unit',
        ItemKind.text => value,
      },
      Outcome.failed => switch (item.kind) {
        ItemKind.number => '$value$unit, outside the limits',
        _ => 'Fail',
      },
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = outcome == Outcome.failed || missing
        ? palette.stamp
        : outcome == Outcome.passed && item.kind != ItemKind.text
        ? palette.pass
        : palette.ink;
    final note = answer?.note.trim() ?? '';
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 13, 12, 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,
            children: [
              Text(
                '$number',
                style: archivo(
                  24,
                  weight: 820,
                  width: LetterWidth.condensed,
                  height: 1,
                  color: palette.ink,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.prompt,
                      style: archivo(15, height: 1.3, color: palette.ink),
                    ),
                    Text(
                      _result,
                      style: archivo(
                        16.5,
                        weight: 720,
                        height: 1.3,
                        color: color,
                      ),
                    ),
                    if (note.isNotEmpty)
                      Text(
                        note,
                        style: archivo(
                          14.5,
                          height: 1.3,
                          color: palette.softInk,
                        ),
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.edit_sharp, size: 20, color: palette.softInk),
            ],
          ),
        ),
      ),
    );
  }
}
