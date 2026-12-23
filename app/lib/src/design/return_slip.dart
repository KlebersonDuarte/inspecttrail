import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';
import 'theme.dart';

/// The paper that comes back clipped to an inspection, with what to correct.
class ReturnSlip extends StatelessWidget {
  const ReturnSlip({
    required this.title,
    required this.reason,
    this.detail,
    super.key,
  });

  static const _paper = Color(0xFFF7FAFA);

  final String title;
  final String reason;
  final String? detail;

  @override
  Widget build(BuildContext context) => Arriving(
    index: 3,
    child: Transform.rotate(
      angle: -0.012,
      child: MergeSemantics(
        child: CustomPaint(
          painter: const _SlipPainter(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(34, 30, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: archivo(
                    24,
                    weight: 820,
                    width: LetterWidth.condensed,
                    height: 1.1,
                    color: Palette.tagStamp,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  reason,
                  style: archivo(
                    16.5,
                    weight: 560,
                    height: 1.4,
                    color: Palette.tagInk,
                  ),
                ),
                if (detail case final detail?) ...[
                  const SizedBox(height: 8),
                  Text(
                    detail,
                    style: archivo(
                      14,
                      height: 1.35,
                      color: const Color(0xFF44605F),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _SlipPainter extends CustomPainter {
  const _SlipPainter();

  static const _tooth = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final teeth = (size.width / _tooth).round();
    final step = size.width / teeth;
    final paper = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height - 5);
    for (var i = teeth; i > 0; i--) {
      paper
        ..lineTo((i - 0.5) * step, size.height)
        ..lineTo((i - 1) * step, size.height - 5);
    }
    paper.close();
    canvas
      ..drawShadow(paper, const Color(0xFF0A2328), 3, false)
      ..drawPath(paper, Paint()..color = ReturnSlip._paper)
      ..drawLine(
        const Offset(22, 0),
        Offset(22, size.height - 6),
        Paint()
          ..color = const Color(0xFFD98A80)
          ..strokeWidth = 1.2,
      );
    _drawClip(canvas, Offset(size.width - 46, -9));
  }

  static void _drawClip(Canvas canvas, Offset origin) {
    Paint wire(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    final clip = Path()
      ..moveTo(origin.dx + 4, origin.dy + 12)
      ..lineTo(origin.dx + 4, origin.dy + 26)
      ..arcToPoint(
        Offset(origin.dx + 14, origin.dy + 26),
        radius: const Radius.circular(5),
        clockwise: false,
      )
      ..lineTo(origin.dx + 14, origin.dy + 5)
      ..arcToPoint(
        Offset(origin.dx, origin.dy + 5),
        radius: const Radius.circular(7),
        clockwise: false,
      )
      ..lineTo(origin.dx, origin.dy + 24);
    canvas
      ..drawPath(clip, wire(const Color(0xFF5F7877), 3.2))
      ..drawPath(clip, wire(const Color(0xFFC9D6D5), 1.4));
  }

  @override
  bool shouldRepaint(_SlipPainter old) => false;
}
