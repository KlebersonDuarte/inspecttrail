import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/palette.dart';
import '../design/security_seal.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import 'correction.dart';
import 'inspection/rules.dart';
import 'store/inspection_store.dart';
import 'store/phone_database.dart';

/// The large tag with everything a person reads to find the equipment.
class LargeTag extends StatelessWidget {
  const LargeTag({
    required this.work,
    required this.children,
    this.onTap,
    this.closesSeal = false,
    super.key,
  });

  static const _holeRadius = 10.0;

  final WorkItem work;
  final List<Widget> children;
  final VoidCallback? onTap;
  final bool closesSeal;

  bool get _sealed => work.inspection?.finishedAt != null;

  @override
  Widget build(BuildContext context) => HangingTag(
    stringLength: _sealed ? SecuritySeal.height : 34,
    seal: _sealed
        ? SecuritySeal(
            text: sealText(work.receipt),
            holeRadius: _holeRadius,
            closes: closesSeal,
          )
        : null,
    holeRadius: _holeRadius,
    degrees: 6,
    period: const Duration(milliseconds: 1100),
    child: MergeSemantics(
      child: TagCard(
        cut: 32,
        holeRadius: _holeRadius,
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 22),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                work.equipment.code,
                style: archivo(
                  68,
                  weight: 850,
                  width: LetterWidth.condensed,
                  height: 1,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              work.equipment.name,
              style: archivo(20, weight: 700, width: 110, height: 1.2),
            ),
            const SizedBox(height: 10),
            Text(
              work.site.name,
              style: archivo(15.5, weight: 620, height: 1.3),
            ),
            Text(work.site.address, style: archivo(15.5, height: 1.3)),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    ),
  );
}

/// When it is due, or how far a started inspection went.
class WorkStatus extends StatelessWidget {
  const WorkStatus({
    required this.work,
    required this.today,
    this.small = false,
    super.key,
  });

  final WorkItem work;
  final DateTime today;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final style = archivo(
      small ? 13.5 : 19,
      weight: small ? 700 : 780,
      height: 1.2,
    );
    final dueOn = work.dueOn;
    final startedOn = switch (work.inspection) {
      Inspection(finishedAt: null, :final startedAt) => startedAt.toLocal(),
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: small ? 4 : 6,
      children: [
        if (work.correctionOf != null) CorrectionMark(small: small),
        if (dueOn != null)
          Text(
            dueText(today, dueOn),
            style: style.copyWith(
              color: dueOn.isBefore(today) ? Palette.tagStamp : Palette.tagInk,
            ),
          ),
        if (startedOn != null && daysBetween(startedOn, today) != 0)
          Text(
            'Started ${shortDate(today, startedOn)}'
            '${work.startedForAnother ? ' for an earlier assignment' : ''}',
            style: style.copyWith(color: Palette.tagStamp),
          ),
        if (work.inspection != null) ...[
          Text(
            '${work.assessment.answered} of ${work.items.length} answered',
            style: style,
          ),
          AnswerHoles(outcomes: work.assessment.outcomes, small: small),
        ],
      ],
    );
  }
}

class AnswerHoles extends StatelessWidget {
  const AnswerHoles({required this.outcomes, this.small = false, super.key});

  final List<Outcome> outcomes;
  final bool small;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Wrap(
      spacing: small ? 4 : 7,
      runSpacing: small ? 4 : 7,
      children: [
        for (final outcome in outcomes)
          PunchHole(
            punched: outcome != Outcome.unanswered,
            size: small ? 10 : 15,
          ),
      ],
    ),
  );
}
