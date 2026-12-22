import 'package:material_ui/material_ui.dart';

import '../dates.dart';
import '../design/palette.dart';
import '../design/tag.dart';
import '../design/theme.dart';
import 'inspection/rules.dart';
import 'store/inspection_store.dart';

/// The large tag with everything a person reads to find the equipment.
class LargeTag extends StatelessWidget {
  const LargeTag({
    required this.work,
    required this.children,
    this.onTap,
    super.key,
  });

  final WorkItem work;
  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => HangingTag(
    stringLength: 34,
    holeRadius: 10,
    degrees: 6,
    period: const Duration(milliseconds: 1100),
    child: MergeSemantics(
      child: TagCard(
        cut: 32,
        holeRadius: 10,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: small ? 4 : 6,
      children: [
        if (dueOn != null)
          Text(
            dueText(today, dueOn),
            style: style.copyWith(
              color: dueOn.isBefore(today)
                  ? const Color(0xFF8E1A0C)
                  : Palette.tagInk,
            ),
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
