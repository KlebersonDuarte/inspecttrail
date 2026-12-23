import '../app_kind.dart';

enum SessionProblem {
  wrongCredentials,
  tooManyAttempts,
  noConnection,
  unavailable,
  storage,
  phoneBlocked,
  cannotSeal,
  expired,
  notRegistered,
  inactive,
  wrongRole;

  bool get isTemporary =>
      this == noConnection ||
      this == unavailable ||
      this == storage ||
      this == phoneBlocked ||
      this == cannotSeal;

  String message(AppKind kind) => switch (this) {
    wrongCredentials => 'The email or the password is incorrect.',
    tooManyAttempts => 'Too many attempts. Wait a few minutes and try again.',
    noConnection => 'No connection. Check your internet and try again.',
    unavailable => 'The service is unavailable. Try again in a moment.',
    storage =>
      'The phone could not save the changes. Free some space and try again.',
    phoneBlocked =>
      'This phone is not accepted. Ask your supervisor to accept it under '
          'Phones. Your inspections stay here.',
    cannotSeal =>
      'The phone could not seal an inspection. It stays here, and the phone '
          'will try again.',
    expired => 'Your session ended. Sign in again.',
    notRegistered => 'This account is not registered in InspectTrail.',
    inactive => 'This account was deactivated. Talk to your supervisor.',
    wrongRole => switch (kind) {
      AppKind.technician =>
        'This app is for technicians. Supervisors use the web panel.',
      AppKind.panel =>
        'This panel is for supervisors. Technicians use the phone app.',
    },
  };
}

class SessionException implements Exception {
  const SessionException(this.problem);

  final SessionProblem problem;

  @override
  String toString() => 'SessionException(${problem.name})';
}
