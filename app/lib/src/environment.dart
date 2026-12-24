import 'package:flutter/foundation.dart';

abstract final class Environment {
  static const _apiUrl = String.fromEnvironment('API_URL');
  static const firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');

  /// The server of the demonstration also answers for the sign-in service.
  static const usesDemoSignIn = bool.fromEnvironment('DEMO_SIGN_IN');

  /// The panel talks to whoever delivered it, on any port or domain.
  static final server = kIsWeb
      ? Uri.parse(Uri.base.origin)
      : Uri.parse(_apiUrl);

  static void check() {
    const required = [firebaseProjectId, firebaseApiKey, firebaseAppId];
    if (required.any((value) => value.isEmpty) || !kIsWeb && _apiUrl.isEmpty) {
      throw StateError('Build with --dart-define-from-file=config/<name>.json');
    }
    if (!kIsWeb) requireProtection(server);
  }

  /// Dart does not follow the Android rule against connections in clear text.
  static void requireProtection(Uri server) {
    final isOnThisDevice = switch (server.host) {
      '127.0.0.1' || 'localhost' => true,
      _ => false,
    };
    if (server.isScheme('https') || server.isScheme('http') && isOnThisDevice) {
      return;
    }
    throw StateError('The server address must use HTTPS: $server');
  }
}
