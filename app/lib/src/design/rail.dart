import 'package:material_ui/material_ui.dart';

import 'palette.dart';

class Rail extends StatelessWidget {
  const Rail({this.height = 10, super.key});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: const CustomPaint(painter: _RailPainter()),
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Offset.zero & size;
    canvas
      ..drawRect(bar, Paint()..color = const Color(0xFF7F9797))
      ..drawRect(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.3),
        Paint()..color = const Color(0xFFC6D4D3),
      )
      ..drawRect(
        Rect.fromLTWH(0, size.height * 0.78, size.width, size.height * 0.22),
        Paint()..color = const Color(0xFF506868),
      );
    for (var x = 18.0; x < size.width; x += 148) {
      final center = Offset(x, size.height * 0.5);
      canvas
        ..drawCircle(
          center,
          size.height * 0.27,
          Paint()..color = const Color(0xFF3A5152),
        )
        ..drawCircle(
          center.translate(-0.5, -0.6),
          size.height * 0.17,
          Paint()..color = const Color(0xFFDDE7E6),
        );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) => false;
}

/// A factory wall: enamel above, darker paint below.
class PaintedWall extends StatelessWidget {
  const PaintedWall({required this.child, this.dado = 0.3, super.key});

  final Widget child;
  final double dado;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _WallPainter(Palette.of(context), dado),
    child: child,
  );
}

class _WallPainter extends CustomPainter {
  const _WallPainter(this.palette, this.dado);

  final Palette palette;
  final double dado;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height * (1 - dado);
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = palette.wall)
      ..drawRect(
        Rect.fromLTRB(0, top, size.width, size.height),
        Paint()..color = palette.structure,
      )
      ..drawRect(
        Rect.fromLTWH(0, top - 14, size.width, 5),
        Paint()..color = palette.structure,
      );
  }

  @override
  bool shouldRepaint(_WallPainter old) =>
      old.palette != palette || old.dado != dado;
}
