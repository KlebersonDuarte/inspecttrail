import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'theme.dart';

/// The plastic seal that is pulled tight through the eyelet of a tag. Whoever
/// opens it has to break it.
class SecuritySeal extends StatelessWidget {
  const SecuritySeal({
    required this.text,
    required this.holeRadius,
    this.closes = false,
    this.broken = false,
    super.key,
  });

  static const height = 66.0;
  static const _body = Size(104, 30);

  final String text;
  final double holeRadius;
  final bool closes;
  final bool broken;

  @override
  Widget build(BuildContext context) {
    final still = broken ? 0.0 : 1.0;
    if (!closes || reducesMotion(context)) return _draw(still);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: still),
      duration: const Duration(milliseconds: 900),
      builder: (_, progress, _) => _draw(progress),
    );
  }

  Widget _draw(double progress) {
    final pulled = const Interval(
      0.15,
      0.72,
      curve: Curves.easeInOutCubic,
    ).transform(progress);
    final click = const Interval(0.72, 1).transform(progress);
    final pulse = click == 0 || click == 1 ? 1.0 : 1 + 0.16 * (1 - click);
    return CustomPaint(
      painter: _StrapPainter(pulled, holeRadius, _body.height),
      child: Align(
        alignment: Alignment.topCenter,
        child: Transform.scale(
          scale: pulse,
          child: Transform.rotate(
            angle: broken ? 0.32 : 0,
            child: CustomPaint(
              painter: const _BodyPainter(),
              child: SizedBox.fromSize(
                size: _body,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: Text(
                        text,
                        key: ValueKey(text),
                        textScaler: TextScaler.noScaling,
                        style: archivo(
                          16,
                          weight: 800,
                          width: LetterWidth.condensed,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _plastic = Color(0xFFC6321F);

class _BodyPainter extends CustomPainter {
  const _BodyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(5),
    );
    canvas
      ..drawRRect(
        body.shift(const Offset(1.5, 2.5)),
        Paint()..color = const Color(0x5507191D),
      )
      ..drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFD23C28), Color(0xFFB02A19)],
          ).createShader(Offset.zero & size),
      );
    final ridge = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1.4;
    for (final x in [5.0, 8.5, size.width - 8.5, size.width - 5]) {
      canvas.drawLine(Offset(x, 6), Offset(x, size.height - 6), ridge);
    }
  }

  @override
  bool shouldRepaint(_BodyPainter old) => false;
}

class _StrapPainter extends CustomPainter {
  const _StrapPainter(this.pulled, this.holeRadius, this.top);

  final double pulled;
  final double holeRadius;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final hole = Offset(middle, size.height - holeRadius * 0.2);
    final end = Offset.lerp(
      Offset(middle + 62, size.height * 0.5),
      Offset(middle + 13, top - 4),
      pulled,
    )!;
    final belly = 34 - 12 * pulled;
    final strap = Path()
      ..moveTo(middle - 13, top - 4)
      ..cubicTo(
        middle - belly,
        top + 14,
        middle - 16,
        size.height - 6,
        hole.dx,
        hole.dy,
      )
      ..cubicTo(
        middle + 16,
        size.height - 6,
        middle + belly + 14 * (1 - pulled),
        top + 14,
        end.dx,
        end.dy,
      );
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    canvas
      ..drawPath(
        strap.shift(const Offset(1.5, 2)),
        line(const Color(0x4007191D), 4.4),
      )
      ..drawPath(strap, line(_plastic, 4.4))
      ..drawPath(
        strap.shift(const Offset(-0.8, -0.4)),
        line(const Color(0x4DFFFFFF), 1),
      );
  }

  @override
  bool shouldRepaint(_StrapPainter old) =>
      old.pulled != pulled || old.holeRadius != holeRadius;
}

/// What is written on the seal: the number of the receipt, when there is one.
String sealText(int? receipt) =>
    receipt == null ? 'Sealed' : 'No. ${'$receipt'.padLeft(6, '0')}';
