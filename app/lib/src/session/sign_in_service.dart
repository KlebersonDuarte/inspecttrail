import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_problem.dart';

abstract interface class SignInService {
  Future<bool> hasAccount();
  Future<void> signIn(String email, String password);
  Future<String> token({bool refresh = false});
  Future<void> signOut();
}

final signInServiceProvider = Provider<SignInService>(
  (ref) => throw UnimplementedError('Provided when the app starts.'),
);

class FirebaseSignInService implements SignInService {
  const FirebaseSignInService(this._firebase);

  final FirebaseAuth _firebase;

  @override
  Future<bool> hasAccount() async =>
      await _firebase.authStateChanges().first != null;

  @override
  Future<void> signIn(String email, String password) => _translate(
    () =>
        _firebase.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<String> token({bool refresh = false}) => _translate(() async {
    final token = await _firebase.currentUser?.getIdToken(refresh);
    return token ?? (throw const SessionException(SessionProblem.expired));
  });

  @override
  Future<void> signOut() => _firebase.signOut();

  static Future<T> _translate<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      throw SessionException(problemFor(e.code));
    }
  }

  static SessionProblem problemFor(String code) => switch (code) {
    'invalid-credential' ||
    'invalid-login-credentials' ||
    'invalid-email' ||
    'user-not-found' ||
    'wrong-password' => SessionProblem.wrongCredentials,
    'too-many-requests' => SessionProblem.tooManyAttempts,
    'network-request-failed' => SessionProblem.noConnection,
    'user-disabled' => SessionProblem.inactive,
    'user-token-expired' ||
    'invalid-user-token' ||
    'user-mismatch' => SessionProblem.expired,
    _ => SessionProblem.unavailable,
  };
}
