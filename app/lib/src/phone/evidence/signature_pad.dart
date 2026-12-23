import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/theme.dart';

final signatureImageProvider =
    Provider<Future<Uint8List> Function(SignatureDrawing drawing)>(
      (ref) =>
          (drawing) => drawing.toPng(),
    );

/// Strokes measured in widths of the pad, so that they survive a rotation of
/// the phone.
class SignatureDrawing extends ChangeNotifier {
  static const aspectRatio = 2.0;
  static const _ink = Color(0xFF12306B);
  static const _shortest = 0.25;
  static const _imageWidth = 1000;

  final _strokes = <List<Offset>>[];

  bool get isEmpty => _strokes.isEmpty;

  /// A dot, or a line made by accident, is not a signature.
  bool get isEnough {
    var length = 0.0;
    for (final stroke in _strokes) {
      for (var i = 1; i < stroke.length; i++) {
        length += (stroke[i] - stroke[i - 1]).distance;
      }
    }
    return length >= _shortest;
  }

  void begin(Offset point) {
    _strokes.add([_inside(point)]);
    notifyListeners();
  }

  void extend(Offset point) {
    final inside = _inside(point);
    if ((_strokes.last.last - inside).distance < 0.002) return;
    _strokes.last.add(inside);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  static Offset _inside(Offset point) =>
      Offset(point.dx.clamp(0, 1), point.dy.clamp(0, 1 / aspectRatio));

  void paint(Canvas canvas, double width) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width * 0.0085
      ..color = _ink;
    for (final stroke in _strokes) {
      final first = stroke.first * width;
      final path = Path()..moveTo(first.dx, first.dy);
      if (stroke.length == 1) path.lineTo(first.dx + 0.1, first.dy);
      for (var i = 1; i < stroke.length; i++) {
        final from = stroke[i - 1] * width;
        final middle = (from + stroke[i] * width) / 2;
        path.quadraticBezierTo(from.dx, from.dy, middle.dx, middle.dy);
        if (i == stroke.length - 1) {
          path.lineTo(stroke[i].dx * width, stroke[i].dy * width);
        }
      }
      canvas.drawPath(path, ink);
    }
  }

  Future<Uint8List> toPng() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawColor(const Color(0xFFFFFFFF), BlendMode.src);
    paint(canvas, _imageWidth.toDouble());
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      _imageWidth,
      _imageWidth ~/ aspectRatio,
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }
}

/// A receipt with a line to sign on. The finger never scrolls the page here.
class SignaturePad extends StatefulWidget {
  const SignaturePad(this.drawing, {super.key});

  final SignatureDrawing drawing;

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  int? _finger;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: SignatureDrawing.aspectRatio,
    child: LayoutBuilder(
      builder: (_, area) {
        Offset place(PointerEvent event) => event.localPosition / area.maxWidth;
        return Semantics(
          label: 'Space to sign with a finger',
          child: RawGestureDetector(
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) {
                if (_finger != null) return;
                _finger = event.pointer;
                FocusScope.of(context).unfocus();
                widget.drawing.begin(place(event));
              },
              onPointerMove: (event) {
                if (event.pointer != _finger || widget.drawing.isEmpty) return;
                widget.drawing.extend(place(event));
              },
              onPointerUp: _lift,
              onPointerCancel: _lift,
              child: ListenableBuilder(
                listenable: widget.drawing,
                builder: (_, _) => Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedOpacity(
                      opacity: widget.drawing.isEmpty ? 1 : 0,
                      duration: Duration(
                        milliseconds: reducesMotion(context) ? 0 : 200,
                      ),
                      child: Center(
                        child: Text(
                          'Sign here',
                          style: archivo(
                            22,
                            weight: 620,
                            color: const Color(0xFF56706F),
                          ),
                        ),
                      ),
                    ),
                    CustomPaint(painter: _PadPainter(widget.drawing)),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  void _lift(PointerEvent event) {
    if (event.pointer == _finger) _finger = null;
  }
}

class _PadPainter extends CustomPainter {
  const _PadPainter(this.drawing) : super(repaint: drawing);

  final SignatureDrawing drawing;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(size.width * 0.08, size.height * 0.78),
      Offset(size.width * 0.92, size.height * 0.78),
      Paint()
        ..color = const Color(0xFF56706F)
        ..strokeWidth = 1.4,
    );
    drawing.paint(canvas, size.width);
  }

  @override
  bool shouldRepaint(_PadPainter old) => old.drawing != drawing;
}
