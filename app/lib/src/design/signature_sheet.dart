import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';
import 'theme.dart';

/// Who signed for the site, or why nobody did.
class SignatureSheet extends StatelessWidget {
  const SignatureSheet({
    required this.text,
    required this.drawing,
    this.action,
    super.key,
  });

  final String text;
  final Uint8List? drawing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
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
          child: switch (drawing) {
            null => null,
            final drawing => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                height: 120,
                color: Colors.white,
                padding: const EdgeInsets.all(6),
                child: Image.memory(
                  drawing,
                  fit: BoxFit.contain,
                  semanticLabel: 'Signature',
                  errorBuilder: (_, _, _) => const SizedBox(),
                ),
              ),
            ),
          },
        ),
        const SizedBox(height: 6),
        Text(text, style: archivo(16, height: 1.35, color: palette.ink)),
        if (action case final action?)
          Align(alignment: Alignment.centerLeft, child: action),
      ],
    );
  }
}
