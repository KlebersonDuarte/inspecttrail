import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

class Stamp extends StatelessWidget {
  const Stamp({
    required this.label,
    required this.color,
    this.degrees = -8,
    this.size = 17,
    this.slams = false,
    super.key,
  });

  final String label;
  final Color color;
  final double degrees;
  final double size;
  final bool slams;

  @override
  Widget build(BuildContext context) {
    final mark = Transform.rotate(
      angle: degrees * pi / 180,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: color, width: size / 7),
          borderRadius: BorderRadius.circular(size / 4),
        ),
        child: Padding(
          padding: EdgeInsets.all(size / 7),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: color, width: size / 18),
              borderRadius: BorderRadius.circular(size / 7),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.55,
                vertical: size * 0.22,
              ),
              child: Text(
                label,
                style: archivo(
                  size,
                  weight: 820,
                  width: LetterWidth.condensed,
                  height: 1.1,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!slams || reducesMotion(context)) return mark;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInCubic,
      builder: (_, progress, child) => Opacity(
        opacity: min(1, progress * 2),
        child: Transform.scale(scale: 1 + (1 - progress) * 1.8, child: child),
      ),
      child: mark,
    );
  }
}
