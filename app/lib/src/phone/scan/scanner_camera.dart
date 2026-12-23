import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../design/palette.dart';
import '../../design/tag.dart';
import '../../design/theme.dart';

typedef CameraBuilder = Widget Function(
  ValueChanged<String> onCode,
  Widget overlay,
);

final cameraProvider = Provider<CameraBuilder>(
  (ref) =>
      (onCode, overlay) => _ScannerCamera(onCode: onCode, overlay: overlay),
);

class _ScannerCamera extends StatefulWidget {
  const _ScannerCamera({required this.onCode, required this.overlay});

  final ValueChanged<String> onCode;
  final Widget overlay;

  @override
  State<_ScannerCamera> createState() => _ScannerCameraState();
}

class _ScannerCameraState extends State<_ScannerCamera> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          final text = capture.barcodes.firstOrNull?.rawValue;
          if (text != null) widget.onCode(text);
        },
        placeholderBuilder: (_) => const ColoredBox(color: Palette.tagInk),
        errorBuilder: (_, error) => CameraFailure(
          denied: error.errorCode == MobileScannerErrorCode.permissionDenied,
          whenDenied:
              'Allow the camera for InspectTrail in the phone settings, or '
              'type the code printed on the tag.',
          whenClosed:
              'It did not open on this phone. Type the code printed on the '
              'tag.',
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _controller,
        builder: (_, state, _) => state.error != null
            ? const SizedBox()
            : Stack(
                fit: StackFit.expand,
                children: [
                  widget.overlay,
                  if (state.torchState != TorchState.unavailable)
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: IconButton(
                            tooltip: state.torchState == TorchState.on
                                ? 'Turn the light off'
                                : 'Turn the light on',
                            iconSize: 28,
                            color: Colors.white,
                            icon: Icon(
                              state.torchState == TorchState.on
                                  ? Icons.flashlight_off_sharp
                                  : Icons.flashlight_on_sharp,
                            ),
                            onPressed: _controller.toggleTorch,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    ],
  );
}

class CameraFailure extends StatelessWidget {
  const CameraFailure({
    required this.denied,
    required this.whenDenied,
    required this.whenClosed,
    super.key,
  });

  final bool denied;
  final String whenDenied;
  final String whenClosed;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.of(context).structure,
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 60),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: HangingTag(
              stringLength: 40,
              stringColor: Palette.metal,
              holeRadius: 8,
              child: TagCard(
                cut: 24,
                holeRadius: 8,
                padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      denied ? 'The camera is blocked' : 'The camera is closed',
                      style: archivo(
                        30,
                        weight: 820,
                        width: LetterWidth.condensed,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(denied ? whenDenied : whenClosed, style: archivo(16)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
