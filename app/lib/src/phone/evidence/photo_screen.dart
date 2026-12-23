import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/motion.dart';
import '../../design/palette.dart';
import '../../design/theme.dart';
import '../../today.dart';
import '../phone_page.dart';
import '../store/inspection_store.dart';
import '../work.dart';
import 'evidence_photo.dart';
import 'photo_camera.dart';
import 'photo_preparation.dart';
import 'photo_turns.dart';

const _waitForShutter = Duration(seconds: 15);

class PhotoScreen extends ConsumerStatefulWidget {
  const PhotoScreen({
    required this.inspectionId,
    required this.itemId,
    super.key,
  });

  final String inspectionId;
  final String itemId;

  @override
  ConsumerState<PhotoScreen> createState() => _PhotoScreenState();
}

class _PhotoScreenState extends ConsumerState<PhotoScreen> {
  Shutter? _shutter;
  bool _working = false;
  int _shots = 0;
  bool _settled = false;
  late final Timer _patience;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
    );
    // Large screens may ignore the request and stay as they are.
    _patience = Timer(
      const Duration(seconds: 1),
      () => setState(() => _settled = true),
    );
  }

  /// The camera keeps the position that the screen had when it opened.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.orientationOf(context) == Orientation.portrait) {
      _settled = true;
    }
  }

  @override
  void dispose() {
    _patience.cancel();
    unawaited(SystemChrome.setPreferredOrientations([]));
    super.dispose();
  }

  void _notify(String text) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _take() async {
    final shutter = _shutter;
    if (_working || shutter == null) return;
    setState(() => _working = true);
    unawaited(HapticFeedback.mediumImpact());
    final prepare = ref.read(photoPreparationProvider);
    final store = ref.read(inspectionStoreProvider);
    final now = ref.read(clockProvider);
    final turns = ref.read(photoTurnsProvider).value ?? 0;
    try {
      final original = await shutter().timeout(_waitForShutter);
      if (mounted) setState(() => _shots++);
      final signatureDropped = await store.addPhoto(
        widget.inspectionId,
        widget.itemId,
        await prepare(original, turns),
        now(),
      );
      if (signatureDropped && mounted) _notify(signatureDroppedText);
    } on PhotoLimitException {
      if (mounted) _notify('This inspection has all the photos it can take.');
    } on Object {
      if (mounted) {
        _notify(
          'The photo was not saved. Try again, and check the phone storage.',
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(photoTurnsProvider, (_, _) {});
    final work = ref.watch(inspectionProvider(widget.inspectionId)).value;
    final item = work?.items
        .where((item) => item.id == widget.itemId)
        .firstOrNull;
    final photos = work?.photosOf(widget.itemId) ?? const [];
    final full =
        photos.length >= maximumPhotosOfItem ||
        (work?.photoCount ?? 0) >= maximumPhotos;
    final ready =
        _shutter != null &&
        !_working &&
        !full &&
        work?.inspection?.finishedAt == null;
    final last = photos.lastOrNull;

    List<Widget> controls() => [
      SizedBox(
        width: 92,
        height: 92,
        child: last == null
            ? null
            : Center(
                child: EvidencePhoto(
                  key: ValueKey(last.id),
                  file: last,
                  index: photos.length - 1,
                  size: 78,
                  develops: _shots > 0,
                ),
              ),
      ),
      _ShutterButton(onPressed: ready ? _take : null, working: _working),
      SizedBox(
        width: 92,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Palette.tag,
                minimumSize: const Size(72, 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: _working ? null : () => Navigator.maybePop(context),
              child: const FittedBox(child: Text('Done')),
            ),
          ],
        ),
      ),
    ];

    final camera = !_settled
        ? const SizedBox.expand()
        : ref.watch(photoCameraProvider)(
            (shutter) => setState(() => _shutter = shutter),
            _Viewfinder(working: _working, shots: _shots),
          );
    final heading = Row(
      children: [
        const BackButton(color: Colors.white),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item?.prompt ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: archivo(
                  17,
                  weight: 680,
                  height: 1.2,
                  color: Colors.white,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  full
                      ? '${photos.length} photos, the limit'
                      : photos.isEmpty
                      ? 'Keep people out of the photo'
                      : '${photos.length} of $maximumPhotosOfItem photos',
                  style: archivo(14, color: const Color(0xFFC3D0CE)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
      ],
    );

    return PopScope(
      canPop: !_working,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: LayoutBuilder(
          builder: (_, area) {
            final lying =
                area.maxWidth > area.maxHeight && area.maxHeight < 560;
            return Scaffold(
              backgroundColor: Palette.tagInk,
              body: SafeArea(
                bottom: lying,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: heading,
                          ),
                          Expanded(child: ClipRect(child: camera)),
                        ],
                      ),
                    ),
                    if (lying)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: controls(),
                        ),
                      ),
                  ],
                ),
              ),
              bottomNavigationBar: lying
                  ? null
                  : BottomShelf(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: controls(),
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

const signatureDroppedText =
    'The answers changed after the signature. The site needs to sign again.';

class _Viewfinder extends StatelessWidget {
  const _Viewfinder({required this.working, required this.shots});

  final bool working;
  final int shots;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(end: working ? 1 : 0),
          duration: Duration(milliseconds: reducesMotion(context) ? 0 : 180),
          curve: Curves.easeOut,
          builder: (_, closed, _) =>
              CustomPaint(painter: _CornersPainter(closed)),
        ),
        if (shots > 0 && !reducesMotion(context))
          TweenAnimationBuilder<double>(
            key: ValueKey(shots),
            tween: Tween(begin: 0.85, end: 0),
            duration: const Duration(milliseconds: 380),
            builder: (_, light, _) =>
                ColoredBox(color: Colors.white.withValues(alpha: light)),
          ),
      ],
    ),
  );
}

/// The corners of a tag, that close in while the photo is taken.
class _CornersPainter extends CustomPainter {
  const _CornersPainter(this.closed);

  final double closed;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = (Offset.zero & size).deflate(16 + 12 * closed);
    final arm = min(42.0, frame.shortestSide * 0.2);
    final cut = arm * 0.45;
    final corners = Path();
    void corner(Offset at, double x, double y) => corners
      ..moveTo(at.dx + arm * x, at.dy)
      ..lineTo(at.dx + cut * x, at.dy)
      ..lineTo(at.dx, at.dy + cut * y)
      ..lineTo(at.dx, at.dy + arm * y);
    corner(frame.topLeft, 1, 1);
    corner(frame.topRight, -1, 1);
    corner(frame.bottomLeft, 1, -1);
    corner(frame.bottomRight, -1, -1);
    Paint line(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square
      ..strokeWidth = width
      ..color = color;
    canvas
      ..drawPath(corners, line(const Color(0x8007191D), 7))
      ..drawPath(corners, line(Palette.tag, 4));
  }

  @override
  bool shouldRepaint(_CornersPainter old) => old.closed != closed;
}

class _ShutterButton extends StatefulWidget {
  const _ShutterButton({required this.onPressed, required this.working});

  final VoidCallback? onPressed;
  final bool working;

  @override
  State<_ShutterButton> createState() => _ShutterButtonState();
}

class _ShutterButtonState extends State<_ShutterButton> {
  bool _touched = false;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onPressed != null,
    label: 'Take photo',
    onTap: widget.onPressed,
    child: GestureDetector(
      excludeFromSemantics: true,
      onTapDown: (_) => setState(() => _touched = true),
      onTapCancel: () => setState(() => _touched = false),
      onTapUp: (_) => setState(() => _touched = false),
      onTap: widget.onPressed,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: _touched || widget.working ? 1 : 0),
        duration: Duration(milliseconds: reducesMotion(context) ? 0 : 110),
        builder: (_, down, _) => CustomPaint(
          size: const Size.square(82),
          painter: _ShutterPainter(
            down,
            enabled: widget.onPressed != null || widget.working,
          ),
        ),
      ),
    ),
  );
}

class _ShutterPainter extends CustomPainter {
  const _ShutterPainter(this.down, {required this.enabled});

  final double down;
  final bool enabled;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final color = enabled ? Palette.tag : const Color(0xFF6B8385);
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF1F6F5), Color(0xFF7F9797)],
          ).createShader(Offset.zero & size),
      )
      ..drawCircle(
        center,
        radius * 0.84,
        Paint()..color = const Color(0xFF0A2328),
      )
      ..drawCircle(center, radius * (0.74 - 0.1 * down), Paint()..color = color)
      ..drawArc(
        Rect.fromCircle(center: center, radius: radius * (0.62 - 0.1 * down)),
        pi * 1.08,
        pi * 0.55,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..color = const Color(0x99FFFFFF),
      );
  }

  @override
  bool shouldRepaint(_ShutterPainter old) =>
      old.down != down || old.enabled != enabled;
}
