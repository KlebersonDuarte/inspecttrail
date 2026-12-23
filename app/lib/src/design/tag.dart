import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'palette.dart';
import 'theme.dart';

class TagBorder extends ShapeBorder {
  const TagBorder({this.cut = 16, this.holeRadius = 6, this.side});

  final double cut;
  final double holeRadius;
  final BorderSide? side;

  Offset holeCenter(Rect rect) =>
      Offset(rect.center.dx, rect.top + holeRadius * 2.2);

  Path _outline(Rect rect) => Path()
    ..moveTo(rect.left + cut, rect.top)
    ..lineTo(rect.right - cut, rect.top)
    ..lineTo(rect.right, rect.top + cut)
    ..lineTo(rect.right, rect.bottom - 3)
    ..arcToPoint(
      Offset(rect.right - 3, rect.bottom),
      radius: const Radius.circular(3),
    )
    ..lineTo(rect.left + 3, rect.bottom)
    ..arcToPoint(
      Offset(rect.left, rect.bottom - 3),
      radius: const Radius.circular(3),
    )
    ..lineTo(rect.left, rect.top + cut)
    ..close();

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path.combine(
    PathOperation.difference,
    _outline(rect),
    Path()..addOval(
      Rect.fromCircle(center: holeCenter(rect), radius: holeRadius * 0.6),
    ),
  );

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side case final side?) {
      canvas.drawPath(
        _outline(rect.deflate(side.width / 2)),
        side.toPaint()..style = PaintingStyle.stroke,
      );
    }
    final center = holeCenter(rect);
    Paint ring(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    final middle = holeRadius * 0.8;
    canvas
      ..drawCircle(center, middle, ring(Palette.metal, holeRadius * 0.42))
      ..drawCircle(center, holeRadius, ring(const Color(0x660A2328), 0.8))
      ..drawArc(
        Rect.fromCircle(center: center, radius: middle),
        3.6,
        1.5,
        false,
        ring(const Color(0xCCFFFFFF), holeRadius * 0.16),
      );
  }

  @override
  ShapeBorder scale(double t) =>
      TagBorder(cut: cut * t, holeRadius: holeRadius * t, side: side?.scale(t));
}

class TagCard extends StatefulWidget {
  const TagCard({
    required this.child,
    this.color = yellow,
    this.tape,
    this.cut = 16,
    this.holeRadius = 6,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.lifted = false,
    this.selected = false,
    super.key,
  });

  static const yellow = Palette.tag;

  final Widget child;
  final Color color;
  final Color? tape;
  final double cut;
  final double holeRadius;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool lifted;
  final bool selected;

  @override
  State<TagCard> createState() => _TagCardState();
}

class _TagCardState extends State<TagCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final TagCard(
      :child,
      :color,
      :tape,
      :cut,
      :holeRadius,
      :padding,
      :onTap,
      :lifted,
      :selected,
    ) = widget;
    final palette = Palette.of(context);
    final border = TagBorder(
      cut: cut,
      holeRadius: holeRadius,
      side: selected || _focused
          ? BorderSide(color: palette.ink, width: 3)
          : null,
    );
    return CustomPaint(
      painter: _TagShadow(border, palette.shadow, lifted ? 9 : 3),
      child: Material(
        color: color,
        shape: border,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onFocusChange: (focused) => setState(() => _focused = focused),
          focusColor: Colors.transparent,
          customBorder: border,
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Palette.tagInk),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: holeRadius * 4),
                if (tape case final tape?)
                  SizedBox(
                    height: 7,
                    child: CustomPaint(painter: TapePainter(tape)),
                  ),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagShadow extends CustomPainter {
  const _TagShadow(this.border, this.color, this.depth);

  final TagBorder border;
  final Color color;
  final double depth;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    border.getOuterPath((Offset.zero & size).translate(depth * 0.7, depth)),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_TagShadow old) =>
      old.color != color || old.depth != depth;
}

class HangingTag extends StatelessWidget {
  const HangingTag({
    required this.child,
    this.stringLength = 26,
    this.stringColor,
    this.seal,
    this.holeRadius = 6,
    this.trigger,
    this.degrees = 7,
    this.period = const Duration(milliseconds: 900),
    this.followsPointer = false,
    super.key,
  });

  final Widget child;
  final double stringLength;
  final Color? stringColor;

  /// Holds the tag instead of the string.
  final Widget? seal;
  final double holeRadius;
  final Object? trigger;
  final double degrees;
  final Duration period;
  final bool followsPointer;

  @override
  Widget build(BuildContext context) => Swinging(
    trigger: trigger,
    degrees: degrees,
    period: period,
    followsPointer: followsPointer,
    child: Stack(
      children: [
        Padding(
          padding: EdgeInsets.only(top: stringLength),
          child: child,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: stringLength + holeRadius * 2.4,
          child: IgnorePointer(
            child:
                seal ??
                CustomPaint(
                  painter: _StringPainter(
                    stringColor ?? Palette.of(context).ink,
                    holeRadius,
                  ),
                ),
          ),
        ),
      ],
    ),
  );
}

class _StringPainter extends CustomPainter {
  const _StringPainter(this.color, this.holeRadius);

  final Color color;
  final double holeRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.width / 2;
    final spread = holeRadius * 0.45;
    canvas.drawPath(
      Path()
        ..moveTo(middle, 0)
        ..quadraticBezierTo(
          middle - spread * 2.4,
          size.height * 0.6,
          middle - spread * 0.5,
          size.height,
        )
        ..moveTo(middle, 0)
        ..quadraticBezierTo(
          middle + spread * 2.4,
          size.height * 0.6,
          middle + spread * 0.5,
          size.height,
        ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => old.color != color;
}

class TapePainter extends CustomPainter {
  const TapePainter(this.color, {this.torn = false});

  final Color color;
  final bool torn;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    if (!torn) {
      path.addRect(Offset.zero & size);
    } else {
      const teeth = 5;
      const depth = 4.0;
      final step = size.height / (teeth * 2);
      path.lineTo(size.width, 0);
      for (var i = 1; i <= teeth * 2; i++) {
        path.lineTo(size.width - (i.isOdd ? depth : 0), step * i);
      }
      for (var i = teeth * 2; i >= 0; i--) {
        path.lineTo(i.isOdd ? depth : 0, step * i);
      }
    }
    canvas
      ..drawPath(path, Paint()..color = color)
      ..clipPath(path);
    final weave = Paint()
      ..color = const Color(0x1FFFFFFF)
      ..strokeWidth = 1;
    for (var x = -size.height; x < size.width; x += 5) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        weave,
      );
    }
  }

  @override
  bool shouldRepaint(TapePainter old) => old.color != color || old.torn != torn;
}

class Tape extends StatelessWidget {
  const Tape({required this.color, required this.label, super.key});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: TapePainter(color, torn: true),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
      child: Text(
        label,
        style: archivo(
          16,
          weight: 720,
          width: LetterWidth.wide,
          height: 1.2,
          color: Colors.white,
        ),
      ),
    ),
  );
}

/// The months printed on an inspection tag, with one of them punched out.
class PunchedMonths extends StatelessWidget {
  const PunchedMonths({required this.month, super.key});

  static const _letters = 'JFMAMJJASOND';

  final int month;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 12; i++)
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _letters[i],
                textScaler: TextScaler.noScaling,
                style: archivo(
                  11,
                  weight: i + 1 == month ? 800 : 500,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 3),
              PunchHole(punched: i + 1 == month),
            ],
          ),
      ],
    ),
  );
}

class PunchHole extends StatelessWidget {
  const PunchHole({required this.punched, this.size = 13, super.key});

  final bool punched;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: punched ? Palette.tagInk : null,
      border: Border.all(
        color: Palette.tagInk.withValues(alpha: punched ? 1 : 0.45),
        width: 1.2,
      ),
    ),
  );
}
