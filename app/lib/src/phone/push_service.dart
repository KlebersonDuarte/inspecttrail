import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PushPermission { unavailable, notAsked, refused, granted }

typedef AssignmentNotice = ({String assignmentId, String title, String body});

/// The notifications of the phone, sent by the server through Google.
abstract interface class PushService {
  Future<PushPermission> permission();

  Future<PushPermission> ask();

  Future<void> register();

  Future<void> unregister();

  /// Takes away what is still shown, so the next person does not see it.
  Future<void> clear();

  /// Where the server finds this phone, after each registration.
  Stream<String> get addresses;

  /// What arrives while the application is on the screen.
  Stream<AssignmentNotice> get arrivals;

  /// What the person touched, also when that opened the application.
  Stream<AssignmentNotice> get openings;
}

/// Without a Firebase project there are no notifications, and nothing else
/// changes.
final pushServiceProvider = Provider<PushService>(
  (ref) => Firebase.apps.any((app) => app.name == defaultFirebaseAppName)
      ? FirebasePushService(FirebaseMessaging.instance)
      : const NoPushService(),
);

class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<PushPermission> permission() async => PushPermission.unavailable;

  @override
  Future<PushPermission> ask() => permission();

  @override
  Future<void> register() async {}

  @override
  Future<void> unregister() async {}

  @override
  Future<void> clear() async {}

  @override
  Stream<String> get addresses => const Stream.empty();

  @override
  Stream<AssignmentNotice> get arrivals => const Stream.empty();

  @override
  Stream<AssignmentNotice> get openings => const Stream.empty();
}

class FirebasePushService implements PushService {
  const FirebasePushService(this._messaging);

  static const _channel = MethodChannel(
    'dev.klebersonduarte.inspecttrail/notifications',
  );

  final FirebaseMessaging _messaging;

  @override
  Future<PushPermission> permission() async =>
      _permissionOf(await _messaging.getNotificationSettings());

  @override
  Future<PushPermission> ask() async =>
      _permissionOf(await _messaging.requestPermission());

  @override
  Future<void> register() => _messaging.register();

  @override
  Future<void> unregister() => _messaging.unregister();

  @override
  Future<void> clear() => _channel.invokeMethod('clear');

  @override
  Stream<String> get addresses => _messaging.onRegistered;

  @override
  Stream<AssignmentNotice> get arrivals =>
      _notices(FirebaseMessaging.onMessage);

  @override
  Stream<AssignmentNotice> get openings async* {
    if (await _messaging.getInitialMessage() case final first?) {
      yield* _notices(Stream.value(first));
    }
    yield* _notices(FirebaseMessaging.onMessageOpenedApp);
  }

  static Stream<AssignmentNotice> _notices(Stream<RemoteMessage> messages) =>
      messages
          .where((message) => message.data['assignmentId'] is String)
          .map(
            (message) => (
              assignmentId: message.data['assignmentId']! as String,
              title: message.notification?.title ?? 'New inspection for you',
              body: message.notification?.body ?? '',
            ),
          );

  static PushPermission _permissionOf(NotificationSettings settings) =>
      switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => PushPermission.granted,
        AuthorizationStatus.notDetermined => PushPermission.notAsked,
        _ => PushPermission.refused,
      };
}
