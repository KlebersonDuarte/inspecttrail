import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../item_kind.dart';
import '../../session/profile.dart';

part 'phone_database.g.dart';

@DataClassName('SavedProfile')
class SavedProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get displayName => text()();
  TextColumn get role => textEnum<Role>()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Sites extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get address => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('Equipment')
class EquipmentTable extends Table {
  @override
  String get tableName => 'equipment';

  TextColumn get id => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get siteId => text().references(Sites, #id)();
  TextColumn get checklistId => text()();
  BoolColumn get available => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ChecklistVersions extends Table {
  TextColumn get id => text()();
  TextColumn get checklistId => text()();
  TextColumn get name => text()();
  IntColumn get number => integer()();
  BoolColumn get current => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class ChecklistItems extends Table {
  TextColumn get id => text()();
  TextColumn get versionId =>
      text().references(ChecklistVersions, #id, onDelete: KeyAction.cascade)();
  IntColumn get position => integer()();
  TextColumn get prompt => text()();
  TextColumn get kind => textEnum<ItemKind>()();
  BoolColumn get required => boolean()();
  RealColumn get minimum => real().nullable()();
  RealColumn get maximum => real().nullable()();
  TextColumn get unit => text().nullable()();
  BoolColumn get photoOnFailure => boolean()();
  BoolColumn get critical => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Assignments extends Table {
  TextColumn get id => text()();
  TextColumn get equipmentId => text().references(EquipmentTable, #id)();
  TextColumn get technicianId => text()();
  TextColumn get dueOn => text()();
  TextColumn get correctionOf => text().nullable()();
  TextColumn get reason => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

enum InspectionResult { passed, failed }

/// Where a finished inspection is on its way to the server.
enum Delivery { waiting, sent, refused }

/// A draft until it has a finish time. The assignment is not a foreign key,
/// because it can be cancelled while the inspection goes on.
class Inspections extends Table {
  TextColumn get id => text()();
  TextColumn get technicianId => text()();
  TextColumn get equipmentId => text().references(EquipmentTable, #id)();
  TextColumn get versionId => text().references(ChecklistVersions, #id)();
  TextColumn get assignmentId => text().nullable()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  TextColumn get result => textEnum<InspectionResult>().nullable()();
  TextColumn get delivery =>
      textEnum<Delivery>().withDefault(const Constant('waiting'))();
  BlobColumn get document => blob().nullable()();
  TextColumn get refusal => text().nullable()();
  DateTimeColumn get sentAt => dateTime().nullable()();
  TextColumn get signerName => text().nullable()();
  TextColumn get signatureAbsence => text().nullable()();
  BlobColumn get seal => blob().nullable()();
  BlobColumn get deviceKey => blob().nullable()();
  TextColumn get correctionOf => text().nullable()();

  /// Stays with the draft when the correction is cancelled.
  TextColumn get returnReason => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Answers extends Table {
  TextColumn get inspectionId =>
      text().references(Inspections, #id, onDelete: KeyAction.cascade)();
  TextColumn get itemId => text().references(ChecklistItems, #id)();
  TextColumn get value => text().withDefault(const Constant(''))();
  TextColumn get note => text().withDefault(const Constant(''))();
  BoolColumn get notApplicable =>
      boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {inspectionId, itemId};
}

enum FileKind { photo, siteSignature }

@TableIndex(name: 'files_of_inspection', columns: {#inspectionId})
class EvidenceFiles extends Table {
  TextColumn get id => text()();
  TextColumn get inspectionId =>
      text().references(Inspections, #id, onDelete: KeyAction.cascade)();
  TextColumn get itemId => text().nullable()();
  TextColumn get kind => textEnum<FileKind>()();
  IntColumn get size => integer()();
  TextColumn get sha256 => text()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Apart from the description, so that a list never loads every photo.
class EvidenceContents extends Table {
  TextColumn get fileId =>
      text().references(EvidenceFiles, #id, onDelete: KeyAction.cascade)();
  BlobColumn get content => blob()();

  @override
  Set<Column<Object>> get primaryKey => {fileId};
}

/// The proof of delivery, which stays after the inspection leaves the phone.
class Receipts extends Table {
  TextColumn get inspectionId => text()();
  IntColumn get sequence => integer()();
  BlobColumn get content => blob()();
  BlobColumn get signature => blob()();
  TextColumn get keyId => text()();

  @override
  Set<Column<Object>> get primaryKey => {inspectionId};
}

enum ReviewDecision { approved, returned }

/// What the supervisor decided about the inspections sent from here.
class Reviews extends Table {
  TextColumn get inspectionId => text()();
  TextColumn get decision => textEnum<ReviewDecision>()();
  TextColumn get reason => text().nullable()();
  DateTimeColumn get decidedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {inspectionId};
}

class Downloads extends Table {
  TextColumn get technicianId => text()();
  DateTimeColumn get completedAt => dateTime()();
  TextColumn get version => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {technicianId};
}

/// The application may open while Android still sends in the background.
final _native = DriftNativeOptions(
  setup: (database) => database.execute('PRAGMA busy_timeout = 5000'),
);

@DriftDatabase(
  tables: [
    SavedProfiles,
    Sites,
    EquipmentTable,
    ChecklistVersions,
    ChecklistItems,
    Assignments,
    Inspections,
    Answers,
    EvidenceFiles,
    EvidenceContents,
    Receipts,
    Reviews,
    Downloads,
  ],
)
class PhoneDatabase extends _$PhoneDatabase {
  PhoneDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'inspecttrail', native: _native));

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) => _wholly(schemaVersion, () async {
      await migrator.createAll();
      await _allowOneDraft();
    }),
    onUpgrade: (migrator, from, to) => _wholly(to, () async {
      if (from < 2) {
        await migrator.addColumn(inspections, inspections.delivery);
        await migrator.addColumn(inspections, inspections.document);
        await migrator.addColumn(inspections, inspections.refusal);
        await migrator.addColumn(inspections, inspections.sentAt);
        await migrator.addColumn(downloads, downloads.version);
      }
      if (from < 3) {
        await migrator.addColumn(inspections, inspections.signerName);
        await migrator.addColumn(inspections, inspections.signatureAbsence);
        await migrator.addColumn(inspections, inspections.seal);
        await migrator.addColumn(inspections, inspections.deviceKey);
        await migrator.createTable(evidenceFiles);
        await migrator.createIndex(filesOfInspection);
        await migrator.createTable(evidenceContents);
        await migrator.createTable(receipts);
      }
      if (from < 4) {
        await migrator.addColumn(assignments, assignments.correctionOf);
        await migrator.addColumn(assignments, assignments.reason);
        await migrator.addColumn(inspections, inspections.correctionOf);
        await migrator.addColumn(inspections, inspections.returnReason);
        await migrator.createTable(reviews);
        await customStatement('DROP INDEX IF EXISTS one_draft_per_equipment');
        await _allowOneDraft();
        // The last list may already have what the old version did not read.
        await customStatement('UPDATE downloads SET version = NULL');
      }
    }),
    beforeOpen: (_) => customStatement('PRAGMA foreign_keys = ON'),
  );

  Future<void> _allowOneDraft() => customStatement(
    'CREATE UNIQUE INDEX one_draft_per_equipment '
    "ON inspections (technician_id, equipment_id, COALESCE(correction_of, '')) "
    'WHERE finished_at IS NULL',
  );

  /// The version is saved with the change, so that an interrupted one starts
  /// again from the beginning instead of leaving the inspections locked.
  Future<void> _wholly(int version, Future<void> Function() change) =>
      transaction(() async {
        await change();
        await customStatement('PRAGMA user_version = $version');
      });
}
