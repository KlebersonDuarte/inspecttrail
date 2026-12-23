import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/palette.dart';
import '../../design/signature_sheet.dart';
import '../store/inspection_store.dart';
import '../work.dart';

class SiteSignature extends ConsumerWidget {
  const SiteSignature({required this.work, required this.onSign, super.key});

  final WorkItem work;

  /// Missing after the inspection is finished.
  final VoidCallback? onSign;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inspection = work.inspection!;
    final content = switch (work.signature) {
      null => null,
      final signature => ref.watch(evidenceProvider(signature.id)),
    };
    final delivered =
        content != null && content.hasValue && content.value == null;
    return ColoredBox(
      color: Palette.of(context).sheet,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: SignatureSheet(
          drawing: content?.value,
          text: switch ((inspection.signerName, inspection.signatureAbsence)) {
            (final name?, _) when delivered =>
              '$name. The signature is on the server.',
            (final name?, _) => name,
            (_, final reason?) => 'Nobody signed. $reason',
            _ => 'Someone from the site confirms what you found.',
          },
          action: onSign != null && work.isSigned
              ? TextButton(onPressed: onSign, child: const Text('Sign again'))
              : null,
        ),
      ),
    );
  }
}
