import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';

const _ink = Palette.tagInk;
const _steel = Color(0xFF8CA3A3);
const _steelLight = Color(0xFFC4D2D1);
const _steelDark = Color(0xFF5A7272);
const _red = Color(0xFFC93421);
const _redLight = Color(0xFFE5604A);
const _redDark = Color(0xFF97220F);
const _paper = Color(0xFFF3F6F4);

Paint _fill(Color color) => Paint()..color = color;

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// A dial from [start] to [start] + [sweep], with the accepted range in green.
void paintGauge(
  Canvas canvas,
  Offset center,
  double radius, {
  required double needle,
  double from = 0.35,
  double to = 0.75,
}) {
  const start = pi * 0.75;
  const sweep = pi * 1.5;
  final face = Rect.fromCircle(center: center, radius: radius * 0.66);
  Offset at(double value, double distance) =>
      center + Offset.fromDirection(start + sweep * value, radius * distance);

  canvas
    ..drawCircle(center, radius, _fill(_steelDark))
    ..drawCircle(center, radius * 0.93, _fill(_steelLight))
    ..drawCircle(center, radius * 0.84, _fill(_paper))
    ..drawArc(
      face,
      start,
      sweep,
      false,
      _stroke(_red, radius * 0.13)..strokeCap = StrokeCap.butt,
    )
    ..drawArc(
      face,
      start + sweep * from,
      sweep * (to - from),
      false,
      _stroke(const Color(0xFF2B8A4B), radius * 0.13)
        ..strokeCap = StrokeCap.butt,
    );
  for (var i = 0; i <= 10; i++) {
    canvas.drawLine(
      at(i / 10, i.isEven ? 0.48 : 0.53),
      at(i / 10, 0.58),
      _stroke(_ink, radius * (i.isEven ? 0.035 : 0.02)),
    );
  }
  canvas
    ..drawLine(
      at(needle, -0.16),
      at(needle, 0.62),
      _stroke(_ink, radius * 0.055),
    )
    ..drawCircle(center, radius * 0.1, _fill(_ink));
}

/// Drawn in a box of 100 by 240.
void _paintExtinguisher(Canvas canvas, double needle, Color rubber) {
  final body = RRect.fromRectAndCorners(
    const Rect.fromLTWH(12, 66, 76, 166),
    topLeft: const Radius.circular(36),
    topRight: const Radius.circular(36),
    bottomLeft: const Radius.circular(7),
    bottomRight: const Radius.circular(7),
  );
  canvas
    ..drawPath(
      Path()
        ..moveTo(38, 36)
        ..cubicTo(-6, 26, -10, 92, 3, 150),
      _stroke(rubber, 7),
    )
    ..drawPath(
      Path()
        ..moveTo(-1, 148)
        ..lineTo(8, 148)
        ..lineTo(12, 186)
        ..lineTo(-2, 186)
        ..close(),
      _fill(rubber),
    )
    ..drawRRect(body, _fill(_red))
    ..save()
    ..clipRRect(body)
    ..drawRect(const Rect.fromLTWH(70, 60, 20, 180), _fill(_redDark))
    ..drawRect(const Rect.fromLTWH(21, 84, 7, 130), _fill(_redLight))
    ..drawRect(const Rect.fromLTWH(10, 219, 80, 14), _fill(_ink))
    ..restore()
    ..drawRect(const Rect.fromLTWH(34, 112, 38, 76), _fill(_paper))
    ..drawRect(const Rect.fromLTWH(34, 112, 38, 15), _fill(Palette.tag));
  for (var i = 0; i < 5; i++) {
    canvas.drawLine(
      Offset(39, 136 + i * 9),
      Offset(i == 4 ? 55 : 67, 136 + i * 9),
      _stroke(_steelDark, 2.2),
    );
  }
  canvas
    ..drawRect(const Rect.fromLTWH(41, 52, 18, 17), _fill(_steel))
    ..drawRect(const Rect.fromLTWH(41, 52, 6, 17), _fill(_steelLight))
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(33, 28, 34, 26),
        const Radius.circular(4),
      ),
      _fill(_steelDark),
    )
    ..drawPath(
      Path()
        ..moveTo(36, 30)
        ..lineTo(94, 12)
        ..moveTo(60, 42)
        ..lineTo(93, 44),
      _stroke(rubber, 7),
    )
    ..drawCircle(const Offset(79, 30), 6, _stroke(Palette.tag, 2.4));
  paintGauge(canvas, const Offset(49, 41), 11, needle: needle);
}

/// Drawn in a box of 150 by 210, with the conduit leaving above it.
void _paintCabinet(Canvas canvas, double conduit) {
  canvas
    ..drawRect(Rect.fromLTWH(68, -conduit, 15, conduit + 4), _fill(_steel))
    ..drawRect(Rect.fromLTWH(71, -conduit, 4, conduit + 4), _fill(_steelLight))
    ..drawRect(const Rect.fromLTWH(61, -9, 29, 10), _fill(_steelDark))
    ..drawRect(const Rect.fromLTWH(0, 0, 150, 210), _fill(_steelDark))
    ..drawRect(const Rect.fromLTWH(0, 0, 144, 204), _fill(_steel))
    ..drawRect(const Rect.fromLTWH(10, 10, 124, 184), _stroke(_steelDark, 2))
    ..drawRect(const Rect.fromLTWH(12, 12, 122, 3), _fill(_steelLight));
  for (final y in const [28.0, 160.0]) {
    canvas.drawRect(Rect.fromLTWH(3, y, 9, 20), _fill(_steelDark));
  }
  canvas
    ..drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(114, 86, 11, 40),
        const Radius.circular(3),
      ),
      _fill(_ink),
    )
    ..drawPath(
      Path()
        ..moveTo(66, 68)
        ..lineTo(96, 120)
        ..lineTo(36, 120)
        ..close(),
      _stroke(_ink, 5),
    )
    ..drawPath(
      Path()
        ..moveTo(66, 68)
        ..lineTo(96, 120)
        ..lineTo(36, 120)
        ..close(),
      _fill(Palette.tag),
    )
    ..drawPath(
      Path()
        ..moveTo(70, 82)
        ..lineTo(57, 102)
        ..lineTo(66, 102)
        ..lineTo(62, 116)
        ..lineTo(76, 97)
        ..lineTo(67, 97)
        ..close(),
      _fill(_ink),
    );
  const lights = [Color(0xFF39B272), Color(0xFF39B272), Palette.tag];
  for (final (i, color) in lights.indexed) {
    final center = Offset(42 + i * 24, 38);
    canvas
      ..drawCircle(center, 8, _fill(_ink))
      ..drawCircle(center, 5.5, _fill(color))
      ..drawCircle(center.translate(-1.6, -1.8), 1.5, _fill(_paper));
  }
  for (var i = 0; i < 5; i++) {
    canvas.drawLine(
      Offset(40, 144 + i * 8),
      Offset(92, 144 + i * 8),
      _stroke(_steelDark, 3),
    );
  }
}

/// A vertical pipe with a gauge, drawn around x = 0.
void _paintPipe(Canvas canvas, double height, double gaugeY, double needle) {
  void flange(double y) {
    canvas
      ..drawRect(Rect.fromLTWH(-25, y, 50, 11), _fill(_steelDark))
      ..drawRect(Rect.fromLTWH(-25, y, 50, 3), _fill(_steelLight))
      ..drawRect(Rect.fromLTWH(-25, y + 13, 50, 11), _fill(_steelDark))
      ..drawRect(Rect.fromLTWH(-25, y + 13, 50, 3), _fill(_steelLight));
    for (final x in const [-20.0, 14.0]) {
      canvas.drawRect(Rect.fromLTWH(x, y - 3, 6, 30), _fill(_ink));
    }
  }

  canvas
    ..drawRect(Rect.fromLTWH(-16, 0, 32, height), _fill(_steel))
    ..drawRect(Rect.fromLTWH(-10, 0, 6, height), _fill(_steelLight))
    ..drawRect(Rect.fromLTWH(9, 0, 7, height), _fill(_steelDark))
    ..drawRect(Rect.fromLTWH(-62, gaugeY - 7, 48, 14), _fill(_steelDark))
    ..drawRect(Rect.fromLTWH(-62, gaugeY - 5, 48, 4), _fill(_steelLight));
  flange(gaugeY + 74);
  final valve = Offset(0, gaugeY + 170);
  canvas
    ..drawCircle(valve, 27, _stroke(_redDark, 9))
    ..drawCircle(valve, 27, _stroke(_red, 6));
  for (var i = 0; i < 3; i++) {
    final spoke = Offset.fromDirection(i * pi / 3 + 0.3, 27);
    canvas.drawLine(valve - spoke, valve + spoke, _stroke(_red, 5));
  }
  canvas.drawCircle(valve, 7, _fill(_ink));
  paintGauge(canvas, Offset(-84, gaugeY), 46, needle: needle, to: 0.8);
}

class EquipmentScene extends StatelessWidget {
  const EquipmentScene({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: reducesMotion(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 2200),
      curve: Curves.elasticOut,
      builder: (_, value, _) => CustomPaint(
        painter: _ScenePainter(
          value,
          Palette.of(context).shadow,
          Theme.of(context).brightness == Brightness.dark ? _steelDark : _ink,
        ),
        size: Size.infinite,
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.pressure, this.shadow, this.rubber);

  final double pressure;
  final Color shadow;
  final Color rubber;

  @override
  void paint(Canvas canvas, Size size) {
    void place(double x, double y, double scale, VoidCallback paint) {
      canvas
        ..save()
        ..translate(x, y)
        ..scale(scale);
      paint();
      canvas.restore();
    }

    final needle = pressure * 0.56;
    if (size.width >= 860) {
      final bottom = size.height;
      final cabinetTop = bottom - 258;
      place(size.width * 0.045, cabinetTop, 1.02, () {
        _paintCabinet(canvas, cabinetTop / 1.02);
      });
      place(size.width * 0.225, bottom - 244, 0.92, () {
        canvas.drawRect(const Rect.fromLTWH(20, 72, 84, 168), _fill(shadow));
        _paintExtinguisher(canvas, needle, rubber);
      });
      place(size.width - 62, 0, 1, () {
        _paintPipe(canvas, bottom, bottom * 0.44, needle);
      });
      return;
    }
    if (size.height < 640) return;
    place(size.width * 0.2, size.height - 232, 0.86, () {
      _paintExtinguisher(canvas, needle, rubber);
    });
    place(size.width - 54, 0, 0.86, () {
      final height = size.height / 0.86;
      _paintPipe(canvas, height, height - 264, needle);
    });
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.pressure != pressure || old.shadow != shadow || old.rubber != rubber;
}
