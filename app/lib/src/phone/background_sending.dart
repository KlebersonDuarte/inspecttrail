import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app_kind.dart';
import '../environment.dart';
import '../session/open_sign_in.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../session/sign_in_service.dart';
import 'phone_routes.dart';
import 'sync.dart';
import 'work.dart';

final backgroundSendingProvider = Provider<BackgroundSending>(
  (ref) => const AndroidBackgroundSending(),
);

/// Android sends what is waiting when there is a connection, even with the
/// application closed.
abstract interface class BackgroundSending {
  Future<void> schedule();

  /// Android asks the application first when it is still open. The answer says
  /// whether there is nothing left to try.
  void onAsked(Future<bool> Function() send);
}

class AndroidBackgroundSending implements BackgroundSending {
  const AndroidBackgroundSending();

  static const _channel = MethodChannel(
    'dev.klebersonduarte.inspecttrail/background',
  );

  @override
  Future<void> schedule() => _channel.invokeMethod('schedule');

  @override
  void onAsked(Future<bool> Function() send) =>
      _channel.setMethodCallHandler((_) => send());

  static Future<void> finished({required bool nothingLeft}) =>
      _channel.invokeMethod('finished', nothingLeft);
}

/// Runs without a screen, in place of `main`.
Future<void> sendWithoutScreen() async {
  WidgetsFlutterBinding.ensureInitialized();
  var nothingLeft = false;
  try {
    Environment.check();
    final signIn = await openSignIn(AppKind.technician);
    final container = ProviderContainer(
      overrides: [
        appKindProvider.overrideWithValue(AppKind.technician),
        signInServiceProvider.overrideWithValue(signIn),
        ...phoneOverrides,
        sessionProvider.overrideWith(UnattendedSession.new),
      ],
    );
    nothingLeft = await sendEverything(container);
    await container.read(phoneDatabaseProvider).close();
    container.dispose();
  } finally {
    await AndroidBackgroundSending.finished(nothingLeft: nothingLeft);
  }
}

/// Returns false when it is worth trying again later.
Future<bool> sendEverything(ProviderContainer container) async {
  final opened = Completer<Session>();
  container.listen(sessionProvider, (_, session) {
    if (session is! SessionOpening && !opened.isCompleted) {
      opened.complete(session);
    }
  }, fireImmediately: true);
  return switch (await opened.future) {
    SignedIn() => container.read(syncProvider.notifier).sendForSystem(),
    SignedOut() => true,
    _ => false,
  };
}

/// Nobody is looking, so the application ends the session when it opens and
/// can say why.
class UnattendedSession extends SessionController {
  @override
  Future<void> end(SessionProblem problem) async {}
}
