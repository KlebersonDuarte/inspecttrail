import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final deviceKeyProvider = Provider<DeviceKey>(
  (ref) => const AndroidDeviceKey(),
);

/// Signs with a key that never leaves the phone, one for each technician.
abstract interface class DeviceKey {
  Future<Uint8List> publicKey(String technicianId);

  /// Fails when the key is no longer the one that the content names.
  Future<Uint8List> sign(
    String technicianId, {
    required Uint8List publicKey,
    required Uint8List content,
  });

  Future<String> model();
}

class AndroidDeviceKey implements DeviceKey {
  const AndroidDeviceKey();

  static const _channel = MethodChannel(
    'dev.klebersonduarte.inspecttrail/device_key',
  );

  @override
  Future<Uint8List> publicKey(String technicianId) async => (await _channel
      .invokeMethod<Uint8List>('publicKey', {'technicianId': technicianId}))!;

  @override
  Future<Uint8List> sign(
    String technicianId, {
    required Uint8List publicKey,
    required Uint8List content,
  }) async => (await _channel.invokeMethod<Uint8List>('sign', {
    'technicianId': technicianId,
    'publicKey': publicKey,
    'content': content,
  }))!;

  @override
  Future<String> model() async =>
      (await _channel.invokeMethod<String>('model'))!;
}
