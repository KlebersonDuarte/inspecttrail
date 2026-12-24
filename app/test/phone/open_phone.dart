import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/phone/background_sending.dart';
import 'package:inspecttrail/src/phone/evidence/device_key.dart';
import 'package:inspecttrail/src/phone/evidence/photo_camera.dart';
import 'package:inspecttrail/src/phone/evidence/photo_preparation.dart';
import 'package:inspecttrail/src/phone/evidence/photo_turns.dart';
import 'package:inspecttrail/src/phone/evidence/signature_pad.dart';
import 'package:inspecttrail/src/phone/phone_routes.dart';
import 'package:inspecttrail/src/phone/push_service.dart';
import 'package:inspecttrail/src/phone/scan/scanner_camera.dart';
import 'package:inspecttrail/src/phone/store/phone_database.dart';
import 'package:inspecttrail/src/phone/work.dart';
import 'package:material_ui/material_ui.dart';

import '../fake_catalog.dart';
import '../fakes.dart';
import 'phone_fixture.dart';

FakeCatalog technicianServer() =>
    FakeCatalog(role: 'technician', name: 'Ana Demo');

/// Opens the phone application, on the same database when it opens again.
Future<PhoneDatabase> openPhone(
  WidgetTester tester, {
  FutureOr<http.Response> Function(http.Request request)? server,
  FutureOr<http.Response> Function()? profile,
  FakeSignInService? signIn,
  PhoneDatabase? database,
  CameraBuilder? camera,
  PhotoCameraBuilder? photoCamera,
  Future<Uint8List> Function(Uint8List original, int turns)? preparation,
  Stream<int> turns = const Stream.empty(),
  FakeDeviceKey? key,
  PushService push = const NoPushService(),
  FakeBackgroundSending? background,
  Future<Uint8List> Function()? signing,
  DateTime Function()? clock,
  Size size = const Size(390, 844),
  bool animations = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: !animations);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

  final kept = database ?? memoryDatabase();
  if (database == null) {
    // After a failed test the screens still listen, and closing never ends.
    addTearDown(
      () => kept.close().timeout(const Duration(seconds: 3), onTimeout: () {}),
    );
  }
  await openApp(
    tester,
    signIn: signIn ?? FakeSignInService(signedIn: true),
    server: server ?? technicianServer().answer,
    api: profile,
    home: phoneRoute,
    clock: clock ?? () => now,
    overrides: [
      ...phoneOverrides,
      phoneDatabaseProvider.overrideWithValue(kept),
      cameraProvider.overrideWithValue(
        camera ??
            (_, overlay) => ColoredBox(color: Colors.grey, child: overlay),
      ),
      deviceKeyProvider.overrideWithValue(key ?? FakeDeviceKey()),
      pushServiceProvider.overrideWithValue(push),
      backgroundSendingProvider.overrideWithValue(
        background ?? FakeBackgroundSending(),
      ),
      photoCameraProvider.overrideWithValue(
        photoCamera ??
            (onReady, overlay) => ReadyCamera(onReady: onReady, child: overlay),
      ),
      photoPreparationProvider.overrideWithValue(
        preparation ?? (original, _) async => original,
      ),
      photoTurnsProvider.overrideWith((ref) => turns),
      signatureImageProvider.overrideWithValue(
        (_) async => await signing?.call() ?? signature,
      ),
    ],
  );
  return kept;
}

class FakeBackgroundSending implements BackgroundSending {
  int scheduled = 0;
  late Future<bool> Function() ask;

  @override
  Future<void> schedule() async => scheduled++;

  @override
  void onAsked(Future<bool> Function() send) => ask = send;
}

class ReadyCamera extends StatefulWidget {
  const ReadyCamera({
    required this.onReady,
    required this.child,
    this.shutter,
    super.key,
  });

  final ValueChanged<Shutter?> onReady;
  final Shutter? shutter;
  final Widget child;

  @override
  State<ReadyCamera> createState() => _ReadyCameraState();
}

class _ReadyCameraState extends State<ReadyCamera> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onReady(widget.shutter ?? () async => photo);
    });
  }

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: Colors.grey, child: widget.child);
}

Future<void> signWithFinger(WidgetTester tester) async {
  final pad = find.byType(SignaturePad);
  await tester.ensureVisible(pad);
  await tester.pumpAndSettle();
  final area = tester.getRect(pad);
  final finger = await tester.startGesture(
    area.centerLeft + const Offset(30, 0),
  );
  for (var step = 1; step <= 10; step++) {
    await finger.moveBy(Offset(area.width * 0.07, step.isEven ? 24 : -24));
  }
  await finger.up();
  await tester.pumpAndSettle();
}
