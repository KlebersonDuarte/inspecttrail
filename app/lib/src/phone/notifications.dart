import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../app.dart';
import '../session/session.dart';
import 'push_service.dart';
import 'store/inspection_store.dart';
import 'sync.dart';
import 'work.dart';

const _waitToLeave = Duration(seconds: 2);

final notificationsProvider =
    NotifierProvider<NotificationsController, PushPermission>(
      NotificationsController.new,
    );

/// Tells the server where this phone is while a technician is signed in, and
/// leads from a notification to its inspection.
class NotificationsController extends Notifier<PushPermission> {
  Future<void> _last = Future.value();
  String? _address;
  bool _kept = false;

  PushService get _push => ref.read(pushServiceProvider);

  @override
  PushPermission build() {
    final user = ref.watch(
      sessionProvider.select(
        (session) => switch (session) {
          SignedIn(:final profile) => profile.id,
          SignedOut() => '',
          _ => null,
        },
      ),
    );
    _kept = false;
    if (user == null) return PushPermission.unavailable;
    if (user.isEmpty) {
      _inOrder(_leave);
      return PushPermission.unavailable;
    }

    final push = _push;
    final lifecycle = AppLifecycleListener(onShow: () => _inOrder(_look));
    final listening = [
      push.addresses.listen((address) {
        _address = address;
        _kept = false;
        _inOrder(_keep);
      }),
      push.arrivals.listen(_announce),
      push.openings.listen((notice) => unawaited(_open(notice))),
    ];
    ref
      ..onDispose(lifecycle.dispose)
      ..onDispose(() {
        for (final subscription in listening) {
          unawaited(subscription.cancel());
        }
      })
      ..listen(syncProvider, (_, status) {
        if (status.running || status.problem != null || _kept) return;
        _inOrder(_address == null ? _look : _keep);
      });
    _inOrder(_look);
    return PushPermission.unavailable;
  }

  Future<void> ask() async {
    final answer = await _push.ask();
    if (!ref.mounted) return;
    state = answer;
    if (answer == PushPermission.granted) _inOrder(_push.register);
  }

  /// Before the session ends, because afterwards the server does not know who
  /// is asking.
  Future<void> forget() async {
    final address = _address;
    if (address == null) return;
    try {
      await ref
          .read(apiClientProvider)
          .post('/notifications/phone/forget', {
            'installationId': address,
          }, (_) => null)
          .timeout(_waitToLeave);
    } on Exception catch (error) {
      debugPrint('The server keeps this phone: ${error.runtimeType}');
    }
  }

  /// One at a time, so that leaving never undoes the next person's arrival.
  void _inOrder(Future<void> Function() step) {
    _last = _last.then((_) async {
      if (!ref.mounted) return;
      try {
        await step();
      } on Exception catch (error) {
        debugPrint('Notifications: ${error.runtimeType}');
      }
    });
  }

  Future<void> _look() async {
    if (ref.read(signedInUserProvider) == null) return;
    final permission = await _push.permission();
    if (!ref.mounted) return;
    state = permission;
    if (permission == PushPermission.granted && _address == null) {
      await _push.register();
    }
  }

  Future<void> _keep() async {
    final address = _address;
    if (address == null || _kept || ref.read(signedInUserProvider) == null) {
      return;
    }
    await ref.read(apiClientProvider).put('/notifications/phone', {
      'installationId': address,
    }, (_) => null);
    _kept = true;
  }

  /// Also when the application opens signed out, because the last person may
  /// have left without a connection.
  Future<void> _leave() async {
    if (!await ref.read(downloadStoreProvider).wasUsed()) return;
    _address = null;
    await _push.clear();
    await _push.unregister();
  }

  void _announce(AssignmentNotice notice) {
    unawaited(ref.read(syncProvider.notifier).send());
    _offer(notice);
  }

  void _offer(AssignmentNotice notice) => _say(
    [notice.title, notice.body].where((text) => text.isNotEmpty).join('. '),
    action: SnackBarAction(
      label: 'See',
      onPressed: () => unawaited(_open(notice)),
    ),
  );

  Future<void> _open(AssignmentNotice notice) async {
    final router = ref.read(routerProvider);
    var work = await _find(notice.assignmentId);
    if (work == null) {
      router.go('/');
      final problem = await ref.read(syncProvider.notifier).send();
      work = await _find(notice.assignmentId);
      if (work == null) {
        _say(
          problem == null
              ? 'This inspection is no longer on your list.'
              : 'This inspection appears when the list is updated.',
        );
        return;
      }
      // The person went on with something else while the list was updating.
      if (router.canPop()) return _offer(notice);
    }
    router.go(locationOf(work));
  }

  Future<WorkItem?> _find(String assignmentId) async {
    final user = ref.mounted ? ref.read(signedInUserProvider) : null;
    if (user == null) return null;
    final work = await ref.read(inspectionStoreProvider).watchWork(user).first;
    return work.open
        .where((item) => item.assignment?.id == assignmentId)
        .firstOrNull;
  }

  void _say(String text, {SnackBarAction? action}) {
    if (!ref.mounted) return;
    ref.read(messengerKeyProvider).currentState
      ?..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(text), action: action, persist: false),
      );
  }
}
