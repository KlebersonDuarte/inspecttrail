import 'package:material_ui/material_ui.dart';

import '../design/palette.dart';
import '../design/rail.dart';
import '../design/theme.dart';

class PhonePage extends StatelessWidget {
  const PhonePage({
    required this.title,
    required this.body,
    this.leading = const BackButton(),
    this.actions = const [],
    this.bottom,
    super.key,
  });

  final String title;
  final Widget body;
  final Widget leading;
  final List<Widget> actions;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaintedWall(
      dado: 0.16,
      child: SafeArea(
        bottom: bottom == null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
              child: Row(
                children: [
                  leading,
                  const SizedBox(width: 4),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        style: archivo(
                          27,
                          weight: 820,
                          width: LetterWidth.condensed,
                          height: 1.1,
                          color: Palette.of(context).ink,
                        ),
                      ),
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
            const Rail.edgeToEdge(height: 12),
            Expanded(child: body),
          ],
        ),
      ),
    ),
    bottomNavigationBar: switch (bottom) {
      null => null,
      final bottom => BottomShelf(child: bottom),
    },
  );
}

/// Keeps the main action where the thumb is.
class BottomShelf extends StatelessWidget {
  const BottomShelf({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ColoredBox(
      color: Palette.of(context).structure,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Rail.edgeToEdge(height: 8),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The yellow action that stands on the dark shelf in both themes.
class ShelfButton extends StatelessWidget {
  const ShelfButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.tag,
        foregroundColor: Palette.tagInk,
        disabledBackgroundColor: const Color(0xFF3B5C60),
        disabledForegroundColor: const Color(0xFFD5E2E0),
        textStyle: archivo(18, weight: 760, height: 1.2),
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          if (icon case final icon?) Icon(icon, size: 26),
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    ),
  );
}
