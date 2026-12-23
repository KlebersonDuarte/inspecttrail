import 'package:material_ui/material_ui.dart';

import '../../design/palette.dart';
import '../../design/theme.dart';
import '../equipment_label.dart';
import '../phone_page.dart';
import '../store/inspection_store.dart';

/// Asks before old answers are used for the assignment of today.
class OldDraftPage extends StatelessWidget {
  const OldDraftPage({
    required this.work,
    required this.today,
    required this.onStartAgain,
    required this.onContinue,
    super.key,
  });

  final WorkItem work;
  final DateTime today;
  final VoidCallback onStartAgain;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => PhonePage(
    title: work.equipment.code,
    bottom: ShelfButton(label: 'Start again', onPressed: onStartAgain),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: LargeTag(
              work: work,
              children: [WorkStatus(work: work, today: today)],
            ),
          ),
        ),
        const SizedBox(height: 28),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'These answers are from an earlier assignment',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  'The equipment may have changed since then. Start again to '
                  'check everything today. If the answers are still right, '
                  'continue with them, and the site signs again.',
                  style: archivo(
                    16,
                    height: 1.45,
                    color: Palette.of(context).ink,
                  ),
                ),
                OutlinedButton(
                  onPressed: onContinue,
                  child: const Text('Continue with these answers'),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
