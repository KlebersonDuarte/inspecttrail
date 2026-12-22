import 'dart:math';

import 'package:material_ui/material_ui.dart';

bool reducesMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// A pendulum that always comes to rest.
class Swinging extends StatefulWidget {
  const Swinging({
    required this.child,
    this.trigger,
    this.degrees = 7,
    this.triggerDegrees = 5,
    this.period = const Duration(milliseconds: 900),
    this.followsPointer = false,
    super.key,
  });

  final Widget child;
  final Object? trigger;
  final double degrees;
  final double triggerDegrees;
  final Duration period;
  final bool followsPointer;

  @override
  State<Swinging> createState() => _SwingingState();
}

class _SwingingState extends State<Swinging>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.period * 3,
  );
  late double _degrees = widget.degrees;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isDismissed) _swing(widget.degrees);
  }

  @override
  void didUpdateWidget(Swinging old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger) _swing(widget.triggerDegrees);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _swing(double degrees) {
    _degrees = degrees;
    if (degrees == 0 || reducesMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  double get _angle {
    final progress = _controller.value;
    final fading = pow(1 - progress, 2.2);
    return _degrees * pi / 180 * fading * cos(progress * 3 * 2 * pi);
  }

  @override
  Widget build(BuildContext context) {
    final swinging = AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.rotate(
        angle: _angle,
        alignment: Alignment.topCenter,
        child: child,
      ),
      child: widget.child,
    );
    if (!widget.followsPointer) return swinging;
    return MouseRegion(
      onEnter: (_) {
        if (!_controller.isAnimating) _swing(2.5);
      },
      child: swinging,
    );
  }
}
