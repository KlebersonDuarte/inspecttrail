import 'package:material_ui/material_ui.dart';

import '../../dates.dart';
import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/stamp.dart';
import '../../design/theme.dart';
import '../../item_kind.dart';
import '../correction.dart';
import '../equipment_label.dart';
import '../evidence/evidence_photo.dart';
import '../evidence/signature_screen.dart';
import '../evidence/site_signature.dart';
import '../store/inspection_store.dart';
import '../store/phone_database.dart';
import 'rules.dart';

/// The whole inspection on one tag, before and after it is finished.
class ReviewPage extends StatelessWidget {
  const ReviewPage({
    required this.work,
    required this.today,
    this.onSelect,
    this.onSign,
    this.slams = false,
    super.key,
  });

  final WorkItem work;
  final DateTime today;
  final ValueChanged<int>? onSelect;
  final VoidCallback? onSign;
  final bool slams;

  @override
  Widget build(BuildContext context) {
    final assessment = work.assessment;
    final result = work.inspection!.result;
    final returned = work.review?.reason;
    final reason = returned ?? work.returnReason;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: LargeTag(
              work: work,
              closesSeal: slams,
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
                      review: work.review,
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
                          ? Palette.tagStamp
                          : Palette.tagPass,
                      size: 32,
                      slams: slams,
                    ),
                  ),
                ] else
                  Text(
                    _forecast(work),
                    style: archivo(16.5, weight: 600, height: 1.3),
                  ),
              ],
            ),
          ),
        ),
        if (reason != null)
          CorrectionSlip(
            title: returned != null
                ? 'Returned for correction'
                : result == null
                ? 'What to correct'
                : 'This corrects',
            reason: reason,
          ),
        const SizedBox(height: 26),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: _Answers(work: work, onSelect: onSelect),
          ),
        ),
        if (assessment.isComplete || work.isSigned) ...[
          const SizedBox(height: 22),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SiteSignature(work: work, onSign: onSign),
            ),
          ),
        ],
      ],
    );
  }

  static String _forecast(WorkItem work) {
    final missing = [
      switch (work.assessment.unanswered.length) {
        0 => null,
        1 => '1 question still needs an answer.',
        final amount => '$amount questions still need an answer.',
      },
      switch (work.assessment.withoutPhoto.length) {
        0 => null,
        1 => '1 failure still needs a photo.',
        final amount => '$amount failures still need a photo.',
      },
    ].nonNulls;
    if (missing.isNotEmpty) return missing.join('\n');
    return '${resultText(work)} '
        '${work.isSigned ? 'Ready to finish.' : 'Now the site signs.'}';
  }
}

class _DeliveryNote extends StatelessWidget {
  const _DeliveryNote({
    required this.inspection,
    required this.review,
    required this.today,
  });

  final Inspection inspection;
  final Review? review;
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
            '${switch (review) {
              Review(decision: ReviewDecision.approved, :final decidedAt) => 'Approved ${clockTime(today, decidedAt.toLocal())}.',
              Review(:final decidedAt) => 'Returned ${clockTime(today, decidedAt.toLocal())}.',
              null => 'Your supervisor can see it.',
            }}',
            style: style,
          ),
          Delivery.refused => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                'The server did not accept this inspection.',
                style: style.copyWith(color: Palette.tagStamp),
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
                missing: assessment.unanswered.contains(item),
                withoutPhoto: assessment.withoutPhoto.contains(item),
                photos: work.photosOf(item.id),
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
    required this.withoutPhoto,
    required this.photos,
    required this.onTap,
  });

  final int number;
  final ChecklistItem item;
  final Answer? answer;
  final Outcome outcome;
  final bool missing;
  final bool withoutPhoto;
  final List<EvidenceFile> photos;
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
    final line = MergeSemantics(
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
                    if (withoutPhoto)
                      Text(
                        'Needs a photo',
                        style: archivo(
                          15.5,
                          weight: 680,
                          height: 1.4,
                          color: palette.stamp,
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
    if (photos.isEmpty) return line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line,
        Padding(
          padding: const EdgeInsets.fromLTRB(46, 0, 12, 16),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              for (final (index, photo) in photos.indexed)
                EvidencePhoto(file: photo, index: index, size: 78),
            ],
          ),
        ),
      ],
    );
  }
}
