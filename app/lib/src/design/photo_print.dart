import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';

double photoTilt(int index) => const [-2.5, 1.8, -1.2, 2.6, -1.8][index % 5];

/// A paper print held by a steel clip, that develops when it is new.
class PhotoPrint extends StatelessWidget {
  const PhotoPrint({
    required this.label,
    required this.image,
    this.placeholder,
    this.onTap,
    this.size = 104,
    this.degrees = 0,
    this.develops = false,
    super.key,
  });

  final String label;

  /// Missing while it loads, or when [placeholder] says why.
  final ImageProvider? image;
  final IconData? placeholder;
  final VoidCallback? onTap;
  final double size;
  final double degrees;
  final bool develops;

  @override
  Widget build(BuildContext context) {
    final border = size * 0.06;
    final clip = size * 0.13;
    final print = Transform.rotate(
      angle: degrees * pi / 180,
      alignment: Alignment.topCenter,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Padding(
            padding: EdgeInsets.only(top: clip),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFFDFEFD),
                boxShadow: [
                  BoxShadow(
                    color: Palette.of(context).shadow,
                    offset: const Offset(2, 3),
                    blurRadius: 1,
                  ),
                ],
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  border,
                  border * 1.6,
                  border,
                  border * 2.2,
                ),
                child: SizedBox(
                  width: size - border * 2,
                  height: size * 0.72,
                  child: _picture(context),
                ),
              ),
            ),
          ),
          CustomPaint(
            size: Size(size * 0.3, clip * 2),
            painter: const _ClipPainter(),
          ),
        ],
      ),
    );
    final tappable = Semantics(
      button: onTap != null,
      image: onTap == null,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null
          ? print
          : InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(4),
              child: print,
            ),
    );
    if (!develops || reducesMotion(context)) return tappable;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (_, progress, child) => Transform.translate(
        offset: Offset(0, (1 - progress) * -46),
        child: Transform.rotate(
          angle: (1 - progress) * 0.22,
          alignment: Alignment.topCenter,
          child: child,
        ),
      ),
      child: tappable,
    );
  }

  Widget _picture(BuildContext context) {
    final blank = ColoredBox(
      color: const Color(0xFFD5E0DE),
      child: Center(
        child: Icon(
          placeholder,
          size: size * 0.32,
          color: const Color(0xFF44605F),
        ),
      ),
    );
    final image = this.image;
    if (image == null) return blank;
    final picture = Image(
      image: ResizeImage.resizeIfNeeded(
        (size * MediaQuery.devicePixelRatioOf(context) * 1.4).ceil(),
        null,
        image,
      ),
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => blank,
    );
    if (!develops || reducesMotion(context)) return picture;
    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 1500),
          curve: Curves.easeInOut,
          builder: (_, dark, _) => ColoredBox(
            color: const Color(0xFF2A2018).withValues(alpha: dark),
          ),
        ),
      ],
    );
  }
}

class _ClipPainter extends CustomPainter {
  const _ClipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final jaw = Rect.fromLTWH(
      0,
      size.height * 0.36,
      size.width,
      size.height * 0.4,
    );
    canvas
      ..drawCircle(
        Offset(size.width / 2, size.height * 0.26),
        size.height * 0.2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.height * 0.1
          ..color = const Color(0xFF5A7272),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          jaw.translate(1, 1.5),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0x5507191D),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(jaw, const Radius.circular(2)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE9F1EF), Color(0xFF84999A)],
          ).createShader(jaw),
      );
  }

  @override
  bool shouldRepaint(_ClipPainter old) => false;
}
