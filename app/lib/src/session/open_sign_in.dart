import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../app_kind.dart';
import '../environment.dart';
import 'sign_in_service.dart';

/// On the phone the sign-in has a Firebase project of its own, because the
/// notifications only work with the default one.
Future<SignInService> openSignIn(AppKind kind) async {
  // Without this, a page reload sends the local session to the real service.
  FirebaseAuth.persistWebEmulatorOrigin = Environment.authEmulator.isNotEmpty;
  final app = await Firebase.initializeApp(
    name: kind == AppKind.technician ? 'sign-in' : null,
    options: const FirebaseOptions(
      apiKey: Environment.firebaseApiKey,
      appId: Environment.firebaseAppId,
      messagingSenderId: '',
      projectId: Environment.firebaseProjectId,
    ),
  );
  final auth = FirebaseAuth.instanceFor(app: app);
  if (Environment.authEmulator.isNotEmpty) {
    final emulator = Uri.parse('http://${Environment.authEmulator}');
    await auth.useAuthEmulator(
      emulator.host,
      emulator.port,
      automaticHostMapping: false,
    );
  }
  return FirebaseSignInService(auth);
}
