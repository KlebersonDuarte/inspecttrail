abstract final class Environment {
  static const apiUrl = String.fromEnvironment('API_URL');
  static const firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const firebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const firebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const authEmulator = String.fromEnvironment('AUTH_EMULATOR');

  static void check() {
    const required = [apiUrl, firebaseProjectId, firebaseApiKey, firebaseAppId];
    if (required.any((value) => value.isEmpty)) {
      throw StateError('Build with --dart-define-from-file=config/<name>.json');
    }
  }
}
