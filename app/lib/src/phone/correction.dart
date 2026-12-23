import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../design/motion.dart';
import '../design/palette.dart';
import '../design/return_slip.dart';
import '../design/theme.dart';

class CorrectionMark extends StatelessWidget {
  const CorrectionMark({this.small = false, super.key});

  final bool small;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      Icon(
        Icons.published_with_changes_sharp,
        size: small ? 16 : 22,
        color: Palette.tagStamp,
      ),
      Expanded(
        child: Text(
          'Correction',
          style: archivo(
            small ? 13.5 : 19,
            weight: 780,
            height: 1.2,
            color: Palette.tagStamp,
          ),
        ),
      ),
    ],
  );
}

class CorrectionSlip extends StatelessWidget {
  const CorrectionSlip({
    required this.reason,
    this.title = 'What to correct',
    super.key,
  });

  final String title;
  final String reason;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 26, 4, 0),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: ReturnSlip(title: title, reason: reason),
      ),
    ),
  );
}

/// Keeps the reason one tap away while the questions are answered.
class CorrectionBanner extends StatelessWidget {
  const CorrectionBanner(this.reason, {super.key});

  final String reason;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: ReturnSlip.paper,
      child: InkWell(
        onTap: () => unawaited(
          showHangingDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              scrollable: true,
              title: const Text('What to correct'),
              content: Text(reason),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Keep inspecting'),
                ),
              ],
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            spacing: 10,
            children: [
              const Icon(
                Icons.published_with_changes_sharp,
                size: 20,
                color: Palette.tagStamp,
              ),
              Expanded(
                child: Text(
                  reason,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: archivo(
                    15,
                    weight: 640,
                    height: 1.2,
                    color: Palette.tagInk,
                  ),
                ),
              ),
              const Icon(
                Icons.open_in_full_sharp,
                size: 18,
                color: Palette.tagInk,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
