import 'package:material_ui/material_ui.dart';

import '../design/palette.dart';
import '../design/tag.dart';

class MissingEquipment extends StatelessWidget {
  const MissingEquipment({required this.onClose, this.code, super.key});

  final String? code;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(
          child: HangingTag(
            stringLength: 34,
            degrees: 10,
            child: SizedBox(
              width: 96,
              child: TagCard(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 18),
                child: Icon(
                  Icons.question_mark_sharp,
                  size: 40,
                  color: Palette.tagInk,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          '${code ?? 'This equipment'} is no longer registered',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        const Text(
          'The records changed while this was open. '
          'The panel already shows the current ones.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onClose,
          child: const Text('Back to the panel'),
        ),
      ],
    ),
  );
}
