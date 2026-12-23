import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../scan/scanner_camera.dart';

/// Takes one photo with the open camera.
typedef Shutter = Future<Uint8List> Function();

typedef PhotoCameraBuilder = Widget Function(
  ValueChanged<Shutter?> onReady,
  Widget overlay,
);

final photoCameraProvider = Provider<PhotoCameraBuilder>(
  (ref) =>
      (onReady, overlay) => _PhotoCamera(onReady: onReady, overlay: overlay),
);

class _PhotoCamera extends StatefulWidget {
  const _PhotoCamera({required this.onReady, required this.overlay});

  /// Receives nothing when the camera closes.
  final ValueChanged<Shutter?> onReady;
  final Widget overlay;

  @override
  State<_PhotoCamera> createState() => _PhotoCameraState();
}

class _PhotoCameraState extends State<_PhotoCamera> {
  static const _denials = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  };

  late final AppLifecycleListener _lifecycle;
  CameraController? _camera;
  String? _failure;
  int _attempt = 0;
  bool _lit = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _close, onShow: _open);
    unawaited(_open());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _attempt++;
    unawaited(_camera?.dispose());
    super.dispose();
  }

  Future<void> _open() async {
    final attempt = ++_attempt;
    CameraController? camera;
    String? failure;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw CameraException('NoCamera', null);
      camera = CameraController(
        cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        ),
        ResolutionPreset.veryHigh,
        enableAudio: false,
      );
      await camera.initialize();
      await camera.setFlashMode(FlashMode.off);
    } on CameraException catch (error) {
      failure = error.code;
    }
    if (!mounted || attempt != _attempt || failure != null) {
      await camera?.dispose();
      camera = null;
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _camera = camera;
      _failure = failure;
      _lit = false;
    });
    widget.onReady(camera == null ? null : _shoot);
  }

  void _close() {
    _attempt++;
    final camera = _camera;
    setState(() => _camera = null);
    widget.onReady(null);
    unawaited(camera?.dispose());
  }

  /// The camera writes a file, which leaves the phone as soon as it is read.
  Future<Uint8List> _shoot() async {
    final file = await _camera!.takePicture();
    try {
      return await file.readAsBytes();
    } finally {
      await _clean(File(file.path).parent);
    }
  }

  static Future<void> _clean(Directory folder) async {
    try {
      await for (final entry in folder.list()) {
        final name = entry.uri.pathSegments.last;
        if (entry is File && name.startsWith('CAP') && name.endsWith('.jpg')) {
          await entry.delete();
        }
      }
    } on FileSystemException {
      // The next photo tries again.
    }
  }

  Future<void> _toggleLight() async {
    final lit = !_lit;
    try {
      await _camera!.setFlashMode(lit ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _lit = lit);
    } on CameraException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          const SnackBar(content: Text('This phone has no light to turn on.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_failure case final failure?) {
      return CameraFailure(
        denied: _denials.contains(failure),
        whenDenied:
            'Allow the camera for InspectTrail in the phone settings and '
            'come back.',
        whenClosed:
            'Close other apps that use the camera, leave this screen and '
            'open it again.',
      );
    }
    final camera = _camera;
    if (camera == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
          semanticsLabel: 'Opening the camera',
        ),
      );
    }
    return Center(
      child: CameraPreview(
        camera,
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.overlay,
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: IconButton.filled(
                  tooltip: _lit ? 'Turn the light off' : 'Turn the light on',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0x9907191D),
                    foregroundColor: Colors.white,
                  ),
                  icon: Icon(
                    _lit
                        ? Icons.flashlight_off_sharp
                        : Icons.flashlight_on_sharp,
                  ),
                  onPressed: _toggleLight,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
