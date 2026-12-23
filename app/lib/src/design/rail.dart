import 'package:material_ui/material_ui.dart';

import 'palette.dart';

class Rail extends StatelessWidget {
  const Rail({this.height = 10, super.key}) : _beyond = 0;

  /// Continues under the camera cutout of a phone lying down.
  const Rail.edgeToEdge({this.height = 10, super.key}) : _beyond = 120;

  final double height;
  final double _beyond;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(painter: _RailPainter(_beyond)),
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter(this.beyond);

  final double beyond;

  @override
  void paint(Canvas canvas, Size size) {
    final bar = Rect.fromLTRB(-beyond, 0, size.width + beyond, size.height);
    canvas
      ..drawRect(bar, Paint()..color = const Color(0xFF7F9797))
      ..drawRect(
        Rect.fromLTWH(bar.left, 0, bar.width, size.height * 0.3),
        Paint()..color = const Color(0xFFC6D4D3),
      )
      ..drawRect(
        Rect.fromLTWH(
          bar.left,
          size.height * 0.78,
          bar.width,
          size.height * 0.22,
        ),
        Paint()..color = const Color(0xFF506868),
      );
    for (var x = beyond > 0 ? 18.0 - 148 : 18.0; x < bar.right; x += 148) {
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
  bool shouldRepaint(_RailPainter old) => old.beyond != beyond;
}

/// Cuts what scrolls away and leaves the sides for [Rail.edgeToEdge].
class SideOverflow extends CustomClipper<Rect> {
  const SideOverflow();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-120, 0, size.width + 120, size.height);

  @override
  bool shouldReclip(SideOverflow old) => false;
}

/// A factory wall: enamel above, and darker paint below on a page that does not
/// scroll. Text that scrolls over the darker paint cannot be read.
class PaintedWall extends StatelessWidget {
  const PaintedWall({required this.child, this.dado = 0, super.key});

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
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.wall);
    if (dado == 0) return;
    final top = size.height * (1 - dado);
    canvas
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
