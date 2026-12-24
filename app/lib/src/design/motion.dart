import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Leaves the field itself. Leaving only the screen would give the field, and
/// the keyboard, back to whoever returns to it.
void closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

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

/// Hangs its child in place, one after the other in a list.
class Arriving extends StatelessWidget {
  const Arriving({required this.child, this.index = 0, super.key});

  static const _step = 45;
  static const _length = 380;

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reducesMotion(context)) return child;
    final wait = min(index, 12) * _step;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: wait + _length),
      curve: Interval(wait / (wait + _length), 1, curve: Curves.easeOutCubic),
      builder: (_, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, (1 - progress) * -22),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Slides a section in from the side of the tag that opened it.
class SlidingSection extends StatefulWidget {
  const SlidingSection({required this.index, required this.child, super.key});

  final int index;
  final Widget child;

  @override
  State<SlidingSection> createState() => _SlidingSectionState();
}

class _SlidingSectionState extends State<SlidingSection>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1,
  );
  late final _progress = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  double _from = 0;

  @override
  void didUpdateWidget(SlidingSection old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index || reducesMotion(context)) return;
    _from = widget.index > old.index ? 48 : -48;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _progress,
    child: AnimatedBuilder(
      animation: _progress,
      builder: (_, child) => Transform.translate(
        offset: Offset(_from * (1 - _progress.value), 0),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// Closes the dialog of [context] and whatever is open over it. A dialog that
/// the person already closed must not take the screen below with it.
void closeDialog<T>(BuildContext context, [T? result]) {
  final route = ModalRoute.of(context);
  if (route == null || !route.isActive) return;
  Navigator.of(context)
    ..popUntil((other) => other == route)
    ..pop(result);
}

/// The second click of a double click must not close what the first one opened,
/// or confirm it.
class SettlingDialog extends StatefulWidget {
  const SettlingDialog({required this.child, super.key});

  static const length = Duration(milliseconds: 400);

  final Widget child;

  @override
  State<SettlingDialog> createState() => _SettlingDialogState();
}

class _SettlingDialogState extends State<SettlingDialog> {
  bool _settled = false;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      SettlingDialog.length,
      () => setState(() => _settled = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: !_settled, child: widget.child);
}

/// Lowers a dialog on its string and pulls it back up when it closes.
Future<T?> showHangingDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    _HangingDialogRoute<T>(
      context: context,
      builder: builder,
      barrierColor: const Color(0x8A07191D),
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    ),
  );
}

class _HangingDialogRoute<T> extends DialogRoute<T> {
  _HangingDialogRoute({
    required super.context,
    required super.builder,
    super.barrierColor,
    super.themes,
  });

  @override
  Duration get transitionDuration => const Duration(milliseconds: 460);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 200);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = FadeTransition(
      opacity: animation.drive(
        CurveTween(curve: const Interval(0, 0.45, curve: Curves.easeOut)),
      ),
      child: child,
    );
    // Outside of the movement, which leaves part of the screen uncovered.
    return SettlingDialog(
      child: reducesMotion(context) ? fade : _lowered(animation, fade),
    );
  }

  Widget _lowered(Animation<double> animation, Widget dialog) =>
      AnimatedBuilder(
        animation: animation,
        builder: (_, child) {
          final closing = animation.status == AnimationStatus.reverse;
          final progress = animation.value;
          final drop = closing
              ? Curves.easeIn.transform(1 - progress)
              : 1 - Curves.easeOutBack.transform(progress);
          final swing = closing
              ? 0.0
              : 0.045 * pow(1 - progress, 1.4) * cos(progress * 3 * pi);
          return Transform.translate(
            offset: Offset(0, -90 * drop),
            child: Transform.rotate(
              angle: swing,
              alignment: Alignment.topCenter,
              child: child,
            ),
          );
        },
        child: dialog,
      );
}

/// The label sinks under the finger, like the face of a real button.
Widget sinkingLabel(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  final pressed = states.contains(WidgetState.pressed);
  return AnimatedSlide(
    offset: Offset(0, pressed ? 0.1 : 0),
    duration: Duration(milliseconds: reducesMotion(context) ? 0 : 110),
    child: AnimatedScale(
      scale: pressed ? 0.95 : 1,
      duration: Duration(milliseconds: reducesMotion(context) ? 0 : 110),
      child: child,
    ),
  );
}

/// Makes room for what appears below. A size animation cannot last zero time,
/// so reduced motion skips it.
class Revealing extends StatelessWidget {
  const Revealing({
    required this.child,
    this.alignment = Alignment.topCenter,
    super.key,
  });

  final Widget? child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final content = child ?? const SizedBox(width: double.infinity);
    if (reducesMotion(context)) return content;
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: alignment,
      child: content,
    );
  }
}
