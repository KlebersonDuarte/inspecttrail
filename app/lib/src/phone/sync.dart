import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../json.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../today.dart';
import 'store/phone_data.dart';
import 'work.dart';

const sentInspectionsStay = Duration(days: 7);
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
    return run();
  }

  Future<void> tryAgain(String inspectionId) async {
    await ref.read(deliveryStoreProvider).tryAgain(inspectionId);
    await send();
  }

  void _wake() {
    ref.invalidate(todayProvider);
    unawaited(run());
  }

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
    return problem;
  }

  void _schedule(SessionProblem? problem) {
    final wait = problem == null
        ? _waitToUpdate
        : _waitToTryAgain[min(_failures, _waitToTryAgain.length - 1)];
    _failures = problem == null ? 0 : _failures + 1;
    _timer = Timer(wait, _wake);
  }

  Future<SessionProblem?> _round(int session, String user) async {
    final unsent = await _send(session, user);
    if (!_isCurrent(session)) return null;
    _show(session, SyncStep.updating);
    await _download(session, user);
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
    final api = ref.read(apiClientProvider);
    final now = ref.read(clockProvider);

    await deliveries.forgetSent(now().subtract(sentInspectionsStay));
    SessionProblem? problem;
    for (final id in await deliveries.waiting(user)) {
      if (!_isCurrent(session)) return null;
      _show(session, SyncStep.sending);
      try {
        final document = await inspections.documentOf(id);
        await guardSession(ref, () => _deliver(api, id, document));
        await deliveries.markSent(id, now());
      } on RefusedException catch (refusal) {
        if (!_isCurrent(session)) return null;
        await deliveries.markRefused(id, refusal.message);
      } on SessionException catch (error) {
        if (error.problem != SessionProblem.unavailable) rethrow;
        problem = error.problem;
      }
    }
    return problem;
  }

  static Future<void> _deliver(
    ApiClient api,
    String id,
    Uint8List document,
  ) async {
    try {
      final stored = await api.putBytes('/inspections/$id', document, _state);
      final state = stored == (id, 'receiving')
          ? await api.post('/inspections/$id/complete', null, _state)
          : stored;
      if (state != (id, 'submitted')) {
        throw const SessionException(SessionProblem.unavailable);
      }
    } on RefusedException catch (refusal) {
      if (refusal.code != 'not_found') rethrow;
      throw const SessionException(SessionProblem.unavailable);
    }
  }

  static (String, String) _state(Object? json) =>
      ((json! as Json)['id']! as String, (json as Json)['status']! as String);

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
