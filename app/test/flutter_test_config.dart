import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The default test font is much wider than the real one.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = File('assets/fonts/Archivo.ttf').readAsBytes();
  await (FontLoader(
    'Archivo',
  )..addFont(font.then(ByteData.sublistView))).load();
  await testMain();
}
