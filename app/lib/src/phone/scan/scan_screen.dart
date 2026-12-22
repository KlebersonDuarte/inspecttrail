import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/tag.dart';
import '../../design/theme.dart';
import '../phone_page.dart';
import '../work.dart';
import 'equipment_code.dart';
import 'scanner_camera.dart';

String _notHere(String code) =>
    '$code is not on this phone. Update the list and try again.';

class ScanScreen extends ConsumerStatefulWidget {
  const ScanScreen({super.key});

  @override
  ConsumerState<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends ConsumerState<ScanScreen> {
  String? _read;
  String? _problem;
  bool _found = false;

  Future<void> _handle(String text) async {
    if (_found || text == _read) return;
    _read = text;
    final code = equipmentCode(text);
    final equipment = code == null
        ? null
        : await ref.read(inspectionStoreProvider).findByCode(code);
    if (!mounted || _found) return;
    if (equipment == null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(
        () => _problem = code == null
            ? 'This QR code is not from an equipment tag.'
            : _notHere(code),
      );
      return;
    }
    _open(equipment.id);
  }

  Future<void> _type() async {
    final id = await showHangingDialog<String>(
      context: context,
      builder: (_) => const _TypedCodeDialog(),
    );
    if (id != null && mounted) _open(id);
  }

  void _open(String id) {
    _found = true;
    HapticFeedback.mediumImpact();
    context.pushReplacement('/equipment/$id');
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: Palette.tagInk,
      body: Stack(
        fit: StackFit.expand,
        children: [
          ref.watch(cameraProvider)(_handle, _Guide(problem: _problem)),
          const SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Padding(
                padding: EdgeInsets.all(8),
                child: BackButton(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomShelf(
        child: ShelfButton(
          label: 'Type the code',
          icon: Icons.dialpad_sharp,
          onPressed: _type,
        ),
      ),
    ),
  );
}

/// Everything around a hole with the shape of a tag gets dark.
class _Guide extends StatelessWidget {
  const _Guide({this.problem});

  final String? problem;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: LayoutBuilder(
      builder: (context, area) {
        final height = (area.maxHeight * 0.5).clamp(150.0, 340.0);
        final width = (height * 0.78).clamp(120.0, area.maxWidth - 64);
        final hole = Rect.fromLTWH(
          (area.maxWidth - width) / 2,
          area.maxHeight * 0.14,
          width,
          height,
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: _SweepingLight(
                builder: (light) => CustomPaint(
                  painter: _GuidePainter(hole, light, problem != null),
                ),
              ),
            ),
            Positioned(
              top: hole.bottom + 18,
              left: 24,
              right: 24,
              bottom: 8,
              child: SingleChildScrollView(
                child: Semantics(
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: Duration(
                      milliseconds: reducesMotion(context) ? 0 : 220,
                    ),
                    child: Text(
                      problem ?? 'Point at the QR code on the tag',
                      key: ValueKey(problem),
                      textAlign: TextAlign.center,
                      style: archivo(
                        19,
                        weight: 680,
                        height: 1.25,
                        color: problem == null ? Colors.white : Palette.tag,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _SweepingLight extends StatefulWidget {
  const _SweepingLight({required this.builder});

  final Widget Function(double light) builder;

  @override
  State<_SweepingLight> createState() => _SweepingLightState();
}

class _SweepingLightState extends State<_SweepingLight>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducesMotion(context)) {
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, _) =>
        widget.builder(Curves.easeInOut.transform(_controller.value)),
  );
}

class _GuidePainter extends CustomPainter {
  const _GuidePainter(this.hole, this.light, this.problem);

  final Rect hole;
  final double light;
  final bool problem;

  @override
  void paint(Canvas canvas, Size size) {
    const border = TagBorder(cut: 26, holeRadius: 9);
    final tag = border.getOuterPath(hole);
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(
            Rect.fromLTRB(-200, -200, size.width + 200, size.height + 200),
          ),
          tag,
        ),
        Paint()..color = const Color(0xB307191D),
      )
      ..drawPath(
        tag,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = problem ? const Color(0xFFFF8A76) : Palette.tag,
      );
    border.paint(canvas, hole);
    final y = hole.top + 48 + (hole.height - 64) * light;
    canvas.drawRect(
      Rect.fromLTWH(hole.left + 10, y, hole.width - 20, 3),
      Paint()
        ..color = Palette.tag
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
  }

  @override
  bool shouldRepaint(_GuidePainter old) =>
      old.hole != hole || old.light != light || old.problem != problem;
}

class _TypedCodeDialog extends ConsumerStatefulWidget {
  const _TypedCodeDialog();

  @override
  ConsumerState<_TypedCodeDialog> createState() => _TypedCodeDialogState();
}

class _TypedCodeDialogState extends ConsumerState<_TypedCodeDialog> {
  final _code = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final code = equipmentCode(_code.text);
    final equipment = code == null
        ? null
        : await ref.read(inspectionStoreProvider).findByCode(code);
    if (!mounted) return;
    if (equipment == null) {
      setState(
        () => _problem = code == null
            ? 'Type the number printed on the tag.'
            : _notHere(code),
      );
      return;
    }
    Navigator.pop(context, equipment.id);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Type the code'),
    content: TextField(
      controller: _code,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(9),
      ],
      style: archivo(
        34,
        weight: 800,
        width: LetterWidth.condensed,
        height: 1.2,
        color: Palette.of(context).ink,
      ),
      decoration: InputDecoration(
        labelText: 'Number on the tag',
        prefixText: 'EQ-',
        errorText: _problem,
      ),
      onSubmitted: (_) => _find(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton(onPressed: _find, child: const Text('Find equipment')),
    ],
  );
}
