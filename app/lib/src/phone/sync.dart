import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../json.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../today.dart';
import 'background_sending.dart';
import 'evidence/device_key.dart';
import 'evidence/server_receipt.dart';
import 'store/inspection_store.dart';
import 'store/phone_data.dart';
import 'work.dart';

const sentInspectionsStay = Duration(days: 7);
const _waitForPhoto = Duration(minutes: 2);
const _waitToUpdate = Duration(minutes: 5);
const _waitToTryAgain = [
  Duration(seconds: 15),
  Duration(seconds: 30),
  Duration(minutes: 1),
];

enum SyncStep { sending, updating }

class SyncStatus {
  const SyncStatus({this.step, this.problem});

  /// Missing while nothing runs.
  final SyncStep? step;
  final SessionProblem? problem;

  bool get running => step != null;
}

final syncProvider = NotifierProvider<SyncController, SyncStatus>(
  SyncController.new,
);

/// Sends what is finished and then updates the list, when the person enters,
/// comes back, finishes an inspection or asks for it, and from time to time
/// while the application is open.
class SyncController extends Notifier<SyncStatus> {
  Future<SessionProblem?>? _current;
  Timer? _timer;
  bool _again = false;
  int _failures = 0;
  int _session = 0;

  @override
  SyncStatus build() {
    final session = ++_session;
    _current = null;
    _failures = 0;
    ref.onDispose(() => _timer?.cancel());
    ref.read(backgroundSendingProvider).onAsked(_answerSystem);
    if (ref.watch(signedInUserProvider) == null) return const SyncStatus();
    final lifecycle = AppLifecycleListener(
      onHide: () => _timer?.cancel(),
      onShow: _wake,
    );
    ref.onDispose(lifecycle.dispose);
    unawaited(
      Future.microtask(() async {
        if (_isCurrent(session)) await run();
      }),
    );
    return const SyncStatus(step: SyncStep.updating);
  }

  Future<SessionProblem?> run() {
    if (_current case final running?) return running;
    _timer?.cancel();
    late final Future<SessionProblem?> started;
    started = _repeat(_session).whenComplete(() {
      if (identical(_current, started)) _current = null;
    });
    return _current = started;
  }

  /// Something new is waiting, also when the sending already passed.
  Future<SessionProblem?> send() {
    _again = _current != null;
    if (ref.read(signedInUserProvider) case final user?) {
      unawaited(_leaveToSystem(user));
    }
    return run();
  }

  /// Returns whether there is nothing left to try while nobody is looking.
  Future<bool> sendForSystem() async {
    final problem = await run();
    if (!ref.mounted) return false;
    final user = ref.read(signedInUserProvider);
    if (user == null || !(problem?.isTemporary ?? true)) return true;
    return (await ref.read(deliveryStoreProvider).waiting(user)).isEmpty;
  }

  Future<bool> _answerSystem() async =>
      switch (ref.mounted ? ref.read(sessionProvider) : null) {
        SignedIn() => sendForSystem(),
        SignedOut() => true,
        _ => false,
      };

  Future<void> tryAgain(String inspectionId) async {
    await ref.read(deliveryStoreProvider).tryAgain(inspectionId);
    await send();
  }

  void _wake() => unawaited(run());

  static bool get _onScreen => !const {
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.detached,
  }.contains(WidgetsBinding.instance.lifecycleState);

  bool _isCurrent(int session) => ref.mounted && _session == session;

  Future<SessionProblem?> _repeat(int session) async {
    final user = ref.read(signedInUserProvider);
    if (user == null) return null;
    SessionProblem? problem;
    do {
      _again = false;
      try {
        problem = await _round(session, user);
      } on SessionException catch (error) {
        problem = error.problem;
      } on Exception {
        problem = SessionProblem.storage;
      }
      if (!_isCurrent(session)) return null;
    } while (_again && problem == null);
    state = SyncStatus(problem: problem);
    _schedule(problem);
    await _leaveToSystem(user);
    return problem;
  }

  /// The phone may be put away at any moment, also before the first attempt.
  Future<void> _leaveToSystem(String user) async {
    try {
      final waiting = await ref.read(deliveryStoreProvider).waiting(user);
      if (waiting.isEmpty || !ref.mounted) return;
      await ref.read(backgroundSendingProvider).schedule();
    } on Exception catch (error) {
      debugPrint('Not left to the system: ${error.runtimeType}');
    }
  }

  void _schedule(SessionProblem? problem) {
    final wait = problem == null
        ? _waitToUpdate
        : _waitToTryAgain[min(_failures, _waitToTryAgain.length - 1)];
    _failures = problem == null ? 0 : _failures + 1;
    if (_onScreen) _timer = Timer(wait, _wake);
  }

  Future<SessionProblem?> _round(int session, String user) async {
    final unsent = await _send(session, user);
    if (!_isCurrent(session)) return null;
    _show(session, SyncStep.updating);
    try {
      await _download(session, user);
    } on SessionException catch (error) {
      if (unsent != SessionProblem.phoneBlocked || !error.problem.isTemporary) {
        rethrow;
      }
    }
    return unsent;
  }

  void _show(int session, SyncStep step) {
    if (_isCurrent(session)) {
      state = SyncStatus(step: step, problem: state.problem);
    }
  }

  /// A problem with one inspection does not hold the next ones.
  Future<SessionProblem?> _send(int session, String user) async {
    final deliveries = ref.read(deliveryStoreProvider);
    final inspections = ref.read(inspectionStoreProvider);
    final now = ref.read(clockProvider);

    await deliveries.forgetSent(now().subtract(sentInspectionsStay));
    SessionProblem? problem;
    final blockedKeys = <String>{};
    for (final id in await deliveries.waiting(user)) {
      if (!_isCurrent(session)) return null;
      _show(session, SyncStep.sending);
      var key = '';
      try {
        final sealed = await inspections.sealed(id);
        if (sealed == null) continue;
        key = base64Encode(sealed.deviceKey);
        if (blockedKeys.contains(key)) continue;
        final receipt = await guardSession(
          ref,
          () => _deliver(session, id, sealed),
        );
        if (receipt == null) return null;
        await deliveries.markSent(id, now(), receipt);
      } on RefusedException catch (refusal) {
        if (!_isCurrent(session)) return null;
        await deliveries.markRefused(id, refusal.message);
      } on PlatformException {
        problem ??= SessionProblem.cannotSeal;
      } on SessionException catch (error) {
        if (error.problem == SessionProblem.noConnection ||
            !error.problem.isTemporary) {
          rethrow;
        }
        if (error.problem == SessionProblem.phoneBlocked) {
          blockedKeys.add(key);
          problem = error.problem;
        } else {
          problem ??= error.problem;
        }
      }
    }
    return problem;
  }

  /// Continues where the last attempt stopped. Returns nothing when the person
  /// left in the middle.
  Future<ServerReceipt?> _deliver(
    int session,
    String id,
    SealedInspection sealed,
  ) async {
    final api = ref.read(apiClientProvider);
    final inspections = ref.read(inspectionStoreProvider);
    var answered = false;
    try {
      var state = await _store(api, id, sealed);
      answered = true;
      for (final file in state.missingFiles) {
        if (!_isCurrent(session)) return null;
        final content = await inspections.contentOf(file);
        if (content == null) {
          throw const RefusedException(
            'photo_lost',
            'A photo of this inspection is no longer on this phone.',
          );
        }
        await api.putBytes(
          '/inspections/$id/files/$file',
          content,
          _DeliveryState.fromJson,
          timeout: _waitForPhoto,
        );
      }
      if (!_isCurrent(session)) return null;
      if (state.id == id && state.receipt == null) {
        state = await api.post(
          '/inspections/$id/complete',
          null,
          _DeliveryState.fromJson,
        );
      }
      if (state.receipt case final receipt?
          when state.id == id && receipt.isFor(id, sealed.document)) {
        return receipt;
      }
      throw const SessionException(SessionProblem.unavailable);
    } on SessionException catch (error) {
      // A photo that does not pass is not a phone without a network, so the
      // next inspections still have their turn.
      if (!answered || error.problem != SessionProblem.noConnection) rethrow;
      throw const SessionException(SessionProblem.unavailable);
    } on RefusedException catch (refusal) {
      if (!_startsAgain.contains(refusal.code)) rethrow;
      throw const SessionException(SessionProblem.unavailable);
    }
  }

  /// The server lost something between two steps, so the next attempt begins
  /// from the first one.
  static const _startsAgain = {'not_found', 'files_missing', 'device_unknown'};

  Future<_DeliveryState> _store(
    ApiClient api,
    String id,
    SealedInspection sealed,
  ) async {
    Future<_DeliveryState> attempt() => api.putBytes(
      '/inspections/$id',
      sealed.document,
      _DeliveryState.fromJson,
      headers: {'X-Signature': base64Encode(sealed.seal)},
    );
    try {
      return await attempt();
    } on RefusedException catch (refusal) {
      if (refusal.code != 'device_unknown') rethrow;
      await api.post('/devices', {
        'publicKey': base64Encode(sealed.deviceKey),
        'model': await ref.read(deviceKeyProvider).model(),
      }, (_) => null);
      return attempt();
    }
  }

  Future<void> _download(int session, String user) async {
    final store = ref.read(downloadStoreProvider);
    final now = ref.read(clockProvider);
    final api = ref.read(apiClientProvider);
    final known = await store.versionOf(user);
    final received = await guardSession(
      ref,
      () => api.getChanged(
        '/sync',
        known,
        (json) => PhoneData.fromJson(json! as Json),
      ),
    );
    if (!_isCurrent(session)) return;
    if (received == null) return store.confirm(user, now());
    final (data, version) = received;
    if (data.technicianId != user) {
      return ref.read(sessionProvider.notifier).end(SessionProblem.expired);
    }
    await store.apply(data, now(), version: version);
  }
}

class _DeliveryState {
  const _DeliveryState({
    required this.id,
    required this.missingFiles,
    required this.receipt,
  });

  factory _DeliveryState.fromJson(Object? json) {
    final state = json! as Json;
    return _DeliveryState(
      id: state['id']! as String,
      missingFiles: (state['missingFiles']! as List<Object?>).cast<String>(),
      receipt: switch (state['receipt']) {
        final Json receipt => ServerReceipt.fromJson(receipt),
        _ => null,
      },
    );
  }

  final String id;
  final List<String> missingFiles;
  final ServerReceipt? receipt;
}
