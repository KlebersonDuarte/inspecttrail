import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import 'rules.dart';

/// One hole for each question, punched out when it gets an answer.
class PunchStrip extends StatefulWidget {
  const PunchStrip({
    required this.outcomes,
    required this.current,
    required this.onSelect,
    super.key,
  });

  final List<Outcome> outcomes;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  State<PunchStrip> createState() => _PunchStripState();
}

class _PunchStripState extends State<PunchStrip> {
  static const _step = 50.0;

  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _follow(jump: true);
  }

  @override
  void didUpdateWidget(PunchStrip old) {
    super.didUpdateWidget(old);
    if (old.current != widget.current) _follow();
  }

  void _follow({bool jump = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scroll.hasClients) return;
        final position = _scroll.position;
        // Still under another screen, so it waits until it is laid out.
        if (!position.hasContentDimensions) return _follow(jump: jump);
        final target =
            (widget.current * _step - position.viewportDimension / 2 + _step)
                .clamp(0.0, position.maxScrollExtent);
        if (jump || reducesMotion(context)) {
          _scroll.jumpTo(target);
        } else {
          _scroll.animateTo(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          );
        }
      });

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _StripPainter(),
    child: SizedBox(
      height: 72,
      child: Center(
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              for (final (index, outcome) in widget.outcomes.indexed)
                SizedBox(
                  width: _step,
                  child: _Hole(
                    number: index + 1,
                    outcome: outcome,
                    current: index == widget.current,
                    onTap: () => widget.onSelect(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _StripPainter extends CustomPainter {
  const _StripPainter();

  /// Reaches the edges of the phone, also behind the camera.
  static const _beyond = 200.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(
        Rect.fromLTRB(-_beyond, 4, size.width + _beyond, size.height + 4),
        Paint()..color = const Color(0x380A2328),
      )
      ..drawRect(
        Rect.fromLTRB(-_beyond, 0, size.width + _beyond, size.height),
        Paint()..color = Palette.tag,
      )
      ..drawRect(
        Rect.fromLTRB(
          -_beyond,
          size.height - 2,
          size.width + _beyond,
          size.height,
        ),
        Paint()..color = const Color(0xFFD9A11C),
      );
  }

  @override
  bool shouldRepaint(_StripPainter old) => false;
}

class _Hole extends StatefulWidget {
  const _Hole({
    required this.number,
    required this.outcome,
    required this.current,
    required this.onTap,
  });

  final int number;
  final Outcome outcome;
  final bool current;
  final VoidCallback onTap;

  @override
  State<_Hole> createState() => _HoleState();
}

class _HoleState extends State<_Hole> with SingleTickerProviderStateMixin {
  late final _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );

  @override
  void didUpdateWidget(_Hole old) {
    super.didUpdateWidget(old);
    final punched =
        old.outcome == Outcome.unanswered &&
        widget.outcome != Outcome.unanswered;
    if (punched && !reducesMotion(context)) _fall.forward(from: 0);
  }

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: widget.current,
    label:
        'Question ${widget.number}, ${switch (widget.outcome) {
          Outcome.unanswered => 'not answered',
          Outcome.passed => 'answered',
          Outcome.failed => 'failed',
          Outcome.notApplicable => 'not applicable',
        }}',
    excludeSemantics: true,
    onTap: widget.onTap,
    child: InkWell(
      onTap: widget.onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${widget.number}',
            textScaler: TextScaler.noScaling,
            style: archivo(
              15,
              weight: widget.current ? 850 : 560,
              height: 1.1,
              color: Palette.tagInk,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedBuilder(
            animation: _fall,
            builder: (_, _) => CustomPaint(
              size: const Size.square(30),
              painter: _HolePainter(
                widget.outcome,
                _fall.value,
                current: widget.current,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _HolePainter extends CustomPainter {
  const _HolePainter(this.outcome, this.fall, {required this.current});

  final Outcome outcome;
  final double fall;
  final bool current;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const radius = 10.0;
    Paint ring(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color;

    if (outcome == Outcome.unanswered) {
      canvas.drawCircle(center, radius, ring(const Color(0x990A2328), 1.6));
    } else {
      canvas
        ..drawCircle(center, radius, Paint()..color = Palette.tagInk)
        ..drawArc(
          Rect.fromCircle(center: center, radius: radius - 1),
          0.3,
          2.5,
          false,
          ring(const Color(0x66FFFFFF), 1.2),
        );
      final mark = ring(Colors.white, 2.2);
      switch (outcome) {
        case Outcome.failed:
          canvas
            ..drawCircle(center, radius + 1.6, ring(Palette.tagStamp, 3.4))
            ..drawLine(
              center.translate(-3.4, -3.4),
              center.translate(3.4, 3.4),
              mark,
            )
            ..drawLine(
              center.translate(3.4, -3.4),
              center.translate(-3.4, 3.4),
              mark,
            );
        case Outcome.notApplicable:
          canvas.drawLine(
            center.translate(-4, 0),
            center.translate(4, 0),
            mark,
          );
        case Outcome.passed || Outcome.unanswered:
      }
    }
    if (current) {
      canvas.drawCircle(center, radius + 4.4, ring(Palette.tagInk, 2.4));
    }
    if (fall < 1) {
      final flat = cos(fall * pi * 3).abs();
      canvas
        ..save()
        ..translate(center.dx + 9 * fall, center.dy + 74 * fall * fall)
        ..rotate(fall * 2.4)
        ..scale(1, 0.25 + 0.75 * flat)
        ..drawCircle(
          Offset.zero,
          radius,
          Paint()
            ..color = const Color(0xFFE8AE1F)
                .withValues(alpha: 1 - fall * fall),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_HolePainter old) =>
      old.outcome != outcome || old.fall != fall || old.current != current;
}
