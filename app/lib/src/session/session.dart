import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api_client.dart';
import '../app_kind.dart';
import 'profile.dart';
import 'profile_store.dart';
import 'session_problem.dart';
import 'sign_in_service.dart';

sealed class Session {
  const Session();
}

class SessionOpening extends Session {
  const SessionOpening();
}

class SessionUnreachable extends Session {
  const SessionUnreachable(this.problem);

  final SessionProblem problem;
}

class SignedOut extends Session {
  const SignedOut({this.problem, this.busy = false});

  final SessionProblem? problem;
  final bool busy;
}

class SignedIn extends Session {
  const SignedIn(this.profile);

  final Profile profile;
}

final sessionProvider = NotifierProvider<SessionController, Session>(
  SessionController.new,
);

class SessionController extends Notifier<Session> {
  @override
  Session build() {
    unawaited(Future.microtask(_restore));
    return const SessionOpening();
  }

  Future<void> retry() {
    state = const SessionOpening();
    return _restore();
  }

  Future<void> signIn(String email, String password) async {
    if (state case SignedOut(busy: true)) return;
    state = const SignedOut(busy: true);
    try {
      await _signInService.signIn(email.trim(), password);
      state = SignedIn(await _allowedProfile());
    } on SessionException catch (e) {
      await _forget();
      state = SignedOut(problem: e.problem);
    } on Exception {
      await _forget();
      state = const SignedOut(problem: SessionProblem.storage);
    }
  }

  Future<void> signOut() async {
    await _forget();
    state = const SignedOut();
  }

  Future<void> end(SessionProblem problem) async {
    if (state is! SignedIn) return;
    await _forget();
    state = SignedOut(problem: problem);
  }

  Future<void> _restore() async {
    try {
      if (!await _signInService.hasAccount()) {
        state = const SignedOut();
        return;
      }
      final kept = await _profileStore.read();
      state = SignedIn(kept ?? await _allowedProfile());
    } on SessionException catch (e) {
      if (e.problem.isTemporary) {
        state = SessionUnreachable(e.problem);
        return;
      }
      await _forget();
      state = SignedOut(problem: e.problem);
    } on Exception {
      state = const SessionUnreachable(SessionProblem.storage);
    }
  }

  Future<Profile> _allowedProfile() async {
    final profile = await ref.read(apiClientProvider).profile();
    if (profile.role != ref.read(appKindProvider).role) {
      throw const SessionException(SessionProblem.wrongRole);
    }
    await _profileStore.save(profile);
    return profile;
  }

  /// The profile is never read without the account, which leaves in any case.
  Future<void> _forget() async {
    try {
      await _profileStore.clear();
    } on Exception catch (error) {
      debugPrint('The profile was not deleted: ${error.runtimeType}');
    }
    await _signInService.signOut();
  }

  ProfileStore get _profileStore => ref.read(profileStoreProvider);

  SignInService get _signInService => ref.read(signInServiceProvider);
}

final signedInUserProvider = Provider<String?>(
  (ref) => switch (ref.watch(sessionProvider)) {
    SignedIn(:final profile) => profile.id,
    _ => null,
  },
);

/// Leaves the application when the server no longer accepts this person.
///
/// A late answer to the previous person does not take the current one out.
Future<T> guardSession<T>(Ref ref, Future<T> Function() request) async {
  final user = ref.read(signedInUserProvider);
  try {
    return await request();
  } on SessionException catch (e) {
    if (!e.problem.isTemporary &&
        ref.mounted &&
        ref.read(signedInUserProvider) == user) {
      await ref.read(sessionProvider.notifier).end(e.problem);
    }
    rethrow;
  }
}
