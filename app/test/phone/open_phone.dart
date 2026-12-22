import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/phone/phone_routes.dart';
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
  if (database == null) addTearDown(kept.close);
  await openApp(
    tester,
    signIn: signIn ?? FakeSignInService(signedIn: true),
    server: server ?? technicianServer().answer,
    api: profile,
    home: phoneRoute,
    overrides: [
      ...phoneOverrides,
      phoneDatabaseProvider.overrideWithValue(kept),
      clockProvider.overrideWithValue(() => now),
      cameraProvider.overrideWithValue(
        camera ??
            (_, overlay) => ColoredBox(color: Colors.grey, child: overlay),
      ),
    ],
  );
  return kept;
}
