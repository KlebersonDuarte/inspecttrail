import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../store/inspection_store.dart';
import '../work.dart';

/// Who signed for the site, or why nobody did.
class SiteSignature extends ConsumerWidget {
  const SiteSignature({required this.work, required this.onSign, super.key});

  final WorkItem work;

  /// Missing after the inspection is finished.
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final signature = work.signature;
    final inspection = work.inspection!;
    final drawing = signature == null
        ? null
        : ref.watch(evidenceProvider(signature.id)).value;
    final text = switch ((signature, inspection.signatureAbsence)) {
      (_?, _) => inspection.signerName!,
      (_, final reason?) => 'Nobody signed. $reason',
      _ => 'Someone from the site confirms what you found.',
    };
    return ColoredBox(
      color: palette.sheet,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Signature of the site',
                style: archivo(18, weight: 740, color: palette.ink),
              ),
            ),
            Revealing(
              child: drawing == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Container(
                        height: 120,
                        color: Colors.white,
                        padding: const EdgeInsets.all(6),
                        child: Image.memory(
                          drawing,
                          fit: BoxFit.contain,
                          semanticLabel: 'Signature',
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(text, style: archivo(16, height: 1.35, color: palette.ink)),
            if (onSign != null && work.isSigned)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onSign,
                  child: const Text('Sign again'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
