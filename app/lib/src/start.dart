import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'app_kind.dart';
import 'environment.dart';

Future<void> start(AppKind kind) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicense);
  Environment.check();

  // Without this, a page reload sends the local session to the real service.
  FirebaseAuth.persistWebEmulatorOrigin = Environment.authEmulator.isNotEmpty;
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: Environment.firebaseApiKey,
      appId: Environment.firebaseAppId,
      messagingSenderId: '',
      projectId: Environment.firebaseProjectId,
    ),
  );
  if (Environment.authEmulator.isNotEmpty) {
    final emulator = Uri.parse('http://${Environment.authEmulator}');
    await FirebaseAuth.instance.useAuthEmulator(
      emulator.host,
      emulator.port,
      automaticHostMapping: false,
    );
  }

  runApp(
    ProviderScope(
      overrides: [appKindProvider.overrideWithValue(kind)],
      child: const InspectTrailApp(),
    ),
  );
}

Stream<LicenseEntry> _fontLicense() async* {
  final text = await rootBundle.loadString('assets/fonts/LICENSE.txt');
  yield LicenseEntryWithLineBreaks(['Archivo'], text);
}
