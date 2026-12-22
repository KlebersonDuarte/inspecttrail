import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'profile.dart';

/// Lets the application open before the server confirms the person.
abstract interface class ProfileStore {
  Future<Profile?> read();
  Future<void> save(Profile profile);
  Future<void> clear();
}

final profileStoreProvider = Provider<ProfileStore>((ref) => const _NoStore());

class _NoStore implements ProfileStore {
  const _NoStore();

  @override
  Future<Profile?> read() async => null;

  @override
  Future<void> save(Profile profile) async {}

  @override
  Future<void> clear() async {}
}
