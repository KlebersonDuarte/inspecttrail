import 'package:material_ui/material_ui.dart';

import '../design/tag.dart';
import '../design/theme.dart';
import 'models.dart';

class EquipmentTag extends StatelessWidget {
  const EquipmentTag({
    required this.equipment,
    required this.tape,
    this.color,
    this.note,
    this.onTap,
    this.lifted = false,
    this.selected = false,
    this.compact = false,
    super.key,
  });

  final Equipment equipment;
  final Color tape;
  final Color? color;
  final Widget? note;
  final VoidCallback? onTap;
  final bool lifted;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: TagCard(
      color: color ?? TagCard.yellow,
      tape: tape,
      cut: compact ? 11 : 16,
      holeRadius: compact ? 4.5 : 6,
      padding: EdgeInsets.fromLTRB(
        compact ? 8 : 13,
        compact ? 6 : 10,
        compact ? 6 : 13,
        compact ? 9 : 13,
      ),
      onTap: onTap,
      lifted: lifted,
      selected: selected,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              equipment.code,
              maxLines: 1,
              style: archivo(
                compact ? 22 : 31,
                weight: 820,
                width: LetterWidth.condensed,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            equipment.name,
            maxLines: compact ? 3 : 2,
            overflow: TextOverflow.ellipsis,
            style: archivo(compact ? 12 : 13.5, weight: 520, height: 1.22),
          ),
          if (note case final note?) ...[const SizedBox(height: 8), note],
        ],
      ),
    ),
  );
}
