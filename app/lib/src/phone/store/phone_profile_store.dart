import '../../session/profile.dart';
import '../../session/profile_store.dart';
import 'phone_database.dart';

class PhoneProfileStore implements ProfileStore {
  const PhoneProfileStore(this._db);

  final PhoneDatabase _db;

  @override
  Future<Profile?> read() async {
    final saved = await _db.select(_db.savedProfiles).getSingleOrNull();
    return saved == null
        ? null
        : Profile(
            id: saved.id,
            displayName: saved.displayName,
            role: saved.role,
          );
  }

  @override
  Future<void> save(Profile profile) => _db.transaction(() async {
    await clear();
    await _db
        .into(_db.savedProfiles)
        .insert(
          SavedProfile(
            id: profile.id,
            displayName: profile.displayName,
            role: profile.role,
          ),
        );
  });

  @override
  Future<void> clear() => _db.delete(_db.savedProfiles).go();
}
