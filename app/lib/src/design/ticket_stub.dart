import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';

/// A perforated ticket. Its stub is torn off when the ticket is opened.
class TicketStub extends StatelessWidget {
  const TicketStub({
    required this.torn,
    required this.color,
    required this.child,
    super.key,
  });

  static const paper = Color(0xFFF7FAFA);
  static const _stub = 46.0;
  static const _gap = 7.0;
  static const _angle = -0.045;

  final bool torn;

  /// The color of the stub, which tells the state from a distance.
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: torn ? 1 : 0),
    duration: Duration(milliseconds: reducesMotion(context) ? 0 : 520),
    curve: Curves.easeOutBack,
    builder: (_, apart, child) => CustomPaint(
      painter: _TicketPainter(apart, color),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(_stub + 22, 14, 16, 14),
            child: child,
          ),
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: _stub,
            child: Transform.rotate(
              angle: _angle * apart,
              alignment: Alignment.bottomLeft,
              child: const Icon(
                Icons.confirmation_number_sharp,
                size: 22,
                color: Palette.tagInk,
              ),
            ),
          ),
        ],
      ),
    ),
    child: SizedBox(width: double.infinity, child: child),
  );
}

class _TicketPainter extends CustomPainter {
  const _TicketPainter(this.apart, this.color);

  static const _hole = 2.6;
  static const _pitch = 9.0;
  static final _outline = Paint()
    ..style = PaintingStyle.stroke
    ..color = const Color(0x4D0A2328);

  final double apart;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const edge = TicketStub._stub;
    final holes = Path();
    final amount = max(1, (size.height / _pitch).round());
    for (var i = 0; i <= amount; i++) {
      holes.addOval(
        Rect.fromCircle(
          center: Offset(edge, i * size.height / amount),
          radius: _hole,
        ),
      );
    }
    Path piece(double left, double right) => Path.combine(
      PathOperation.difference,
      Path()..addRect(Rect.fromLTRB(left, 0, right, size.height)),
      holes,
    );

    final body = piece(
      edge,
      size.width,
    ).shift(Offset(TicketStub._gap * apart, 0));
    canvas
      ..save()
      ..clipRect(Rect.fromLTRB(-20, -20, size.width, size.height + 20))
      ..drawShadow(body, const Color(0xFF0A2328), 2.5, false)
      ..drawPath(body, Paint()..color = TicketStub.paper)
      ..drawPath(body, _outline)
      ..restore()
      ..save()
      ..translate(0, size.height)
      ..rotate(TicketStub._angle * apart)
      ..translate(0, -size.height);
    final stub = piece(0, edge);
    canvas
      ..drawShadow(stub, const Color(0xFF0A2328), 2.5, false)
      ..drawPath(stub, Paint()..color = color)
      ..drawPath(stub, _outline)
      ..restore();
  }

  @override
  bool shouldRepaint(_TicketPainter old) =>
      old.apart != apart || old.color != color;
}
