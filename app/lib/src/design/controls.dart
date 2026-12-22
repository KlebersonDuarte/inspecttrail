import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'equipment_art.dart';
import 'motion.dart';
import 'palette.dart';
import 'theme.dart';

/// Brushed metal with a screw in each corner.
class SteelPlate extends StatelessWidget {
  const SteelPlate({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _PlatePainter(),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 24, 18, 20),
      child: child,
    ),
  );
}

class _PlatePainter extends CustomPainter {
  const _PlatePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final plate = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(6),
    );
    canvas
      ..drawRRect(
        plate.shift(const Offset(2, 4)),
        Paint()..color = const Color(0x4007191D),
      )
      ..drawRRect(
        plate,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFD3DFDD), Color(0xFFA9BCBB)],
          ).createShader(Offset.zero & size),
      )
      ..drawRRect(
        plate.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = const Color(0x99FFFFFF),
      );
    for (final center in [
      const Offset(12, 12),
      Offset(size.width - 12, 12),
      Offset(12, size.height - 12),
      Offset(size.width - 12, size.height - 12),
    ]) {
      final slot = Offset.fromDirection(center.dx + center.dy, 3.4);
      canvas
        ..drawCircle(center, 5, Paint()..color = const Color(0xFF5A7272))
        ..drawCircle(center, 4, Paint()..color = const Color(0xFFC9D6D4))
        ..drawLine(
          center - slot,
          center + slot,
          Paint()
            ..color = const Color(0xFF3A5152)
            ..strokeWidth = 1.4,
        );
    }
  }

  @override
  bool shouldRepaint(_PlatePainter old) => false;
}

/// A button like the ones on a machine, that stays down when chosen.
class PushButton extends StatefulWidget {
  const PushButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.chosen,
    required this.onPressed,
    this.diameter = 104,
    super.key,
  });

  final String label;
  final IconData icon;
  final Color color;
  final bool chosen;
  final VoidCallback onPressed;
  final double diameter;

  @override
  State<PushButton> createState() => _PushButtonState();
}

class _PushButtonState extends State<PushButton> {
  bool _touched = false;
  bool _focused = false;

  void _touch(bool touched) => setState(() => _touched = touched);

  @override
  Widget build(BuildContext context) {
    final down = _touched ? 1.0 : (widget.chosen ? 0.72 : 0.0);
    return Semantics(
      button: true,
      selected: widget.chosen,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowFocusHighlight: (focused) => setState(() => _focused = focused),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onPressed(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _touch(true),
          onTapCancel: () => _touch(false),
          onTapUp: (_) => _touch(false),
          onTap: widget.onPressed,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: down),
                duration: Duration(
                  milliseconds: reducesMotion(context) ? 0 : 130,
                ),
                curve: Curves.easeOut,
                builder: (_, down, icon) => CustomPaint(
                  size: Size.square(widget.diameter),
                  painter: _PushPainter(
                    color: widget.color,
                    down: down,
                    lit: widget.chosen,
                    focused: _focused,
                  ),
                  child: SizedBox.square(
                    dimension: widget.diameter,
                    child: Transform.translate(
                      offset: Offset(0, -7 + 7 * down),
                      child: icon,
                    ),
                  ),
                ),
                child: Icon(
                  widget.icon,
                  size: widget.diameter * 0.42,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                widget.label,
                textAlign: TextAlign.center,
                style: archivo(
                  19,
                  weight: widget.chosen ? 820 : 640,
                  height: 1.2,
                  color: Palette.tagInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PushPainter extends CustomPainter {
  const _PushPainter({
    required this.color,
    required this.down,
    required this.lit,
    required this.focused,
  });

  final Color color;
  final double down;
  final bool lit;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final cap = radius * 0.72;
    final face = center.translate(0, -7 + 7 * down);
    final dark = Color.lerp(color, Colors.black, 0.42)!;
    final light = Color.lerp(color, Colors.white, lit ? 0.34 : 0.1)!;

    if (lit) {
      canvas.drawCircle(
        center,
        radius * 0.98,
        Paint()
          ..color = light.withValues(alpha: 0.75)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.16),
      );
    }
    canvas
      ..drawCircle(
        center,
        radius * 0.94,
        Paint()..color = const Color(0xFF4C6363),
      )
      ..drawCircle(
        center,
        radius * 0.88,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF1F6F5), Color(0xFF7F9797)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      )
      ..drawCircle(center, cap + 3, Paint()..color = const Color(0xFF24393B))
      ..drawCircle(center.translate(0, 1), cap, Paint()..color = dark)
      ..drawCircle(
        face,
        cap,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.5),
            colors: [light, color],
            stops: const [0, 0.85],
          ).createShader(Rect.fromCircle(center: face, radius: cap)),
      )
      ..drawArc(
        Rect.fromCircle(center: face, radius: cap * 0.84),
        pi * 1.08,
        pi * 0.55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = const Color(0x8CFFFFFF),
      );
    if (focused) {
      canvas.drawCircle(
        center,
        radius - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Palette.tagInk,
      );
    }
  }

  @override
  bool shouldRepaint(_PushPainter old) =>
      old.down != down ||
      old.lit != lit ||
      old.color != color ||
      old.focused != focused;
}

/// A dial that shows where a reading falls between the accepted limits.
class LimitGauge extends StatelessWidget {
  const LimitGauge({
    required this.reading,
    this.minimum,
    this.maximum,
    this.size = 168,
    super.key,
  });

  final double? reading;
  final double? minimum;
  final double? maximum;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (start, end) = scaleFor(minimum, maximum);
    double place(double value) => (value - start) / (end - start);
    final needle = switch (reading) {
      null => 0.0,
      final reading => place(reading).clamp(-0.03, 1.03),
    };
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: needle),
        duration: Duration(milliseconds: reducesMotion(context) ? 0 : 900),
        curve: Curves.elasticOut,
        builder: (_, needle, _) => CustomPaint(
          size: Size.square(size),
          painter: _GaugePainter(
            needle,
            minimum == null ? 0 : place(minimum!),
            maximum == null ? 1 : place(maximum!),
          ),
        ),
      ),
    );
  }

  static (double, double) scaleFor(double? minimum, double? maximum) {
    switch ((minimum, maximum)) {
      case (final minimum?, final maximum?):
        final margin = max((maximum - minimum) * 0.75, 0.5);
        final start = minimum - margin;
        return (minimum >= 0 ? max(0, start) : start, maximum + margin);
      case (null, final maximum?):
        final span = max(maximum.abs(), 1);
        return (maximum - span, maximum + span * 0.6);
      case (final minimum?, null):
        final span = max(minimum.abs(), 1);
        return (minimum - span * 0.6, minimum + span);
      case _:
        return (0, 1);
    }
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter(this.needle, this.from, this.to);

  final double needle;
  final double from;
  final double to;

  @override
  void paint(Canvas canvas, Size size) => paintGauge(
    canvas,
    size.center(Offset.zero),
    size.width / 2,
    needle: needle,
    from: from,
    to: to,
  );

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.needle != needle || old.from != from || old.to != to;
}

class HazardStripe extends StatelessWidget {
  const HazardStripe({this.height = 10, super.key});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: const CustomPaint(painter: _HazardPainter()),
  );
}

class _HazardPainter extends CustomPainter {
  const _HazardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawRect(Offset.zero & size, Paint()..color = Palette.tag);
    final ink = Paint()..color = Palette.tagInk;
    const width = 12.0;
    for (var x = -size.height; x < size.width; x += width * 2) {
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..lineTo(x + size.height, 0)
          ..lineTo(x + size.height + width, 0)
          ..lineTo(x + width, size.height)
          ..close(),
        ink,
      );
    }
  }

  @override
  bool shouldRepaint(_HazardPainter old) => false;
}

/// The small light of a control panel, blinking while something runs.
class PilotLamp extends StatefulWidget {
  const PilotLamp({required this.color, this.blinks = false, super.key});

  final Color color;
  final bool blinks;

  @override
  State<PilotLamp> createState() => _PilotLampState();
}

class _PilotLampState extends State<PilotLamp>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(PilotLamp old) {
    super.didUpdateWidget(old);
    if (old.blinks != widget.blinks) _update();
  }

  void _update() {
    if (widget.blinks && !reducesMotion(context)) {
      _controller.repeat(reverse: true);
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => CustomPaint(
        size: const Size.square(18),
        painter: _LampPainter(widget.color, _controller.value),
      ),
    ),
  );
}

class _LampPainter extends CustomPainter {
  const _LampPainter(this.color, this.light);

  final Color color;
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    canvas
      ..drawCircle(
        center,
        11,
        Paint()
          ..color = color.withValues(alpha: 0.5 * light)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawCircle(center, 9, Paint()..color = const Color(0xFF4C6363))
      ..drawCircle(center, 7.5, Paint()..color = const Color(0xFFDDE7E6))
      ..drawCircle(
        center,
        6,
        Paint()
          ..color = Color.lerp(
            Color.lerp(color, Colors.black, 0.55),
            color,
            light,
          )!,
      )
      ..drawCircle(
        center.translate(-1.8, -2),
        1.6,
        Paint()..color = const Color(0xB3FFFFFF),
      );
  }

  @override
  bool shouldRepaint(_LampPainter old) =>
      old.color != color || old.light != light;
}
