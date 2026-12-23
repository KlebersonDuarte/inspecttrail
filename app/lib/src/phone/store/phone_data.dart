import 'package:drift/drift.dart';

import '../../item_kind.dart';
import '../../json.dart';
import 'phone_database.dart';

/// Everything the server sends for working without a connection.
class PhoneData {
  PhoneData.fromJson(Json json)
    : technicianId = json['technicianId']! as String,
      sites = listOf(json['sites'], Site.fromJson),
      equipment = listOf(json['equipment'], _equipment),
      versions = listOf(json['checklists'], _version),
      items = [
        for (final checklist in listOf(json['checklists'], (json) => json))
          for (final (position, item) in listOf(
            checklist['items'],
            (json) => json,
          ).indexed)
            _item(checklist['versionId']! as String, position, item),
      ],
      assignments = [
        for (final list in ['assignments', 'corrections'])
          ...listOf(
            json[list] ?? const <Object>[],
            (item) => Assignment(
              id: item['id']! as String,
              equipmentId: item['equipmentId']! as String,
              technicianId: json['technicianId']! as String,
              dueOn: item['dueOn']! as String,
              correctionOf: item['correctionOf'] as String?,
              reason: item['reason'] as String?,
            ),
          ),
      ],
      reviews = listOf(
        json['reviews'] ?? const <Object>[],
        (item) => Review(
          inspectionId: item['inspectionId']! as String,
          decision: ReviewDecision.values.byName(item['decision']! as String),
          reason: item['reason'] as String?,
          decidedAt: DateTime.parse(item['decidedAt']! as String),
        ),
      );

  final String technicianId;
  final List<Site> sites;
  final List<Equipment> equipment;
  final List<ChecklistVersion> versions;
  final List<ChecklistItem> items;
  final List<Assignment> assignments;
  final List<Review> reviews;

  static Equipment _equipment(Json json) => Equipment(
    id: json['id']! as String,
    code: json['code']! as String,
    name: json['name']! as String,
    siteId: json['siteId']! as String,
    checklistId: json['checklistId']! as String,
    available: true,
  );

  static ChecklistVersion _version(Json json) => ChecklistVersion(
    id: json['versionId']! as String,
    checklistId: json['checklistId']! as String,
    name: json['name']! as String,
    number: json['number']! as int,
    current: true,
  );

  static ChecklistItem _item(String versionId, int position, Json json) =>
      ChecklistItem(
        id: json['id']! as String,
        versionId: versionId,
        position: position,
        prompt: json['prompt']! as String,
        kind: ItemKind.values.singleWhere((kind) => kind.code == json['kind']),
        required: json['required']! as bool,
        minimum: (json['minimum'] as num?)?.toDouble(),
        maximum: (json['maximum'] as num?)?.toDouble(),
        unit: json['unit'] as String?,
        photoOnFailure: json['photoOnFailure']! as bool,
        critical: json['critical']! as bool,
      );
}

class DownloadStore {
  const DownloadStore(this._db);

  final PhoneDatabase _db;

  /// Whether somebody already worked on this phone.
  Future<bool> wasUsed() async =>
      await (_db.select(_db.downloads)..limit(1)).getSingleOrNull() != null;

  /// Replaces the catalog, but keeps whatever an inspection still uses.
  Future<void> apply(PhoneData data, DateTime now, {String? version}) =>
      _db.transaction(() async {
        await _db.delete(_db.assignments).go();
        await _db.delete(_db.reviews).go();
        await _db
            .update(_db.equipmentTable)
            .write(const EquipmentTableCompanion(available: Value(false)));
        await _db
            .update(_db.checklistVersions)
            .write(const ChecklistVersionsCompanion(current: Value(false)));
        await _db.batch(
          (batch) => batch
            ..insertAllOnConflictUpdate(_db.sites, data.sites)
            ..insertAllOnConflictUpdate(_db.equipmentTable, data.equipment)
            ..insertAllOnConflictUpdate(_db.checklistVersions, data.versions)
            ..insertAll(
              _db.checklistItems,
              data.items,
              mode: InsertMode.insertOrIgnore,
            )
            ..insertAll(_db.assignments, data.assignments)
            ..insertAll(_db.reviews, data.reviews),
        );
        await _db.customUpdate(
          'DELETE FROM equipment WHERE NOT available '
          'AND id NOT IN (SELECT equipment_id FROM inspections)',
          updates: {_db.equipmentTable},
          updateKind: UpdateKind.delete,
        );
        await _db.customUpdate(
          'DELETE FROM checklist_versions WHERE NOT current '
          'AND id NOT IN (SELECT version_id FROM inspections)',
          updates: {_db.checklistVersions, _db.checklistItems},
          updateKind: UpdateKind.delete,
        );
        await _db.customUpdate(
          'DELETE FROM sites WHERE id NOT IN (SELECT site_id FROM equipment)',
          updates: {_db.sites},
          updateKind: UpdateKind.delete,
        );
        // The lists of other people left the phone with their assignments.
        await _db.delete(_db.downloads).go();
        await _db
            .into(_db.downloads)
            .insertOnConflictUpdate(
              Download(
                technicianId: data.technicianId,
                completedAt: now,
                version: version,
              ),
            );
      });

  Future<String?> versionOf(String technicianId) async =>
      (await (_db.select(_db.downloads)
                ..where((row) => row.technicianId.equals(technicianId)))
              .getSingleOrNull())
          ?.version;

  /// The server answered that nothing changed.
  Future<void> confirm(String technicianId, DateTime now) =>
      (_db.update(_db.downloads)
            ..where((row) => row.technicianId.equals(technicianId)))
          .write(DownloadsCompanion(completedAt: Value(now)));

  Stream<DateTime?> watchLast(String technicianId) =>
      (_db.select(_db.downloads)
            ..where((row) => row.technicianId.equals(technicianId)))
          .watchSingleOrNull()
          .map((download) => download?.completedAt.toLocal());
}
