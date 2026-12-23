import 'package:drift/drift.dart';

import '../evidence/server_receipt.dart';
import 'phone_database.dart';

class SentInspection {
  const SentInspection({
    required this.id,
    required this.code,
    required this.name,
    required this.result,
    required this.sentAt,
    this.review,
  });

  final String id;
  final String code;
  final String name;
  final InspectionResult result;
  final DateTime sentAt;
  final Review? review;
}

/// What happened to each finished inspection after it left the phone.
class DeliveryStore {
  const DeliveryStore(this._db);

  final PhoneDatabase _db;

  Future<List<String>> waiting(String technicianId) =>
      (_db.select(_db.inspections)
            ..where(
              (row) =>
                  row.technicianId.equals(technicianId) &
                  row.finishedAt.isNotNull() &
                  row.delivery.equalsValue(Delivery.waiting),
            )
            ..orderBy([(row) => OrderingTerm.asc(row.finishedAt)]))
          .map((row) => row.id)
          .get();

  /// The assignment leaves with the inspection. The next download is complete,
  /// so an assignment that came back to this person appears again.
  ///
  /// The photos leave the phone only here, with the receipt of the server.
  Future<void> markSent(String id, DateTime now, ServerReceipt receipt) =>
      _db.transaction(() async {
        final inspection = await (_db.select(
          _db.inspections,
        )..where((row) => row.id.equals(id))).getSingle();
        await _write(
          id,
          InspectionsCompanion(
            delivery: const Value(Delivery.sent),
            sentAt: Value(now),
            refusal: const Value(null),
          ),
        );
        await _db
            .into(_db.receipts)
            .insertOnConflictUpdate(
              Receipt(
                inspectionId: id,
                sequence: receipt.sequence,
                content: receipt.content,
                signature: receipt.signature,
                keyId: receipt.keyId,
              ),
            );
        final files = _db.selectOnly(_db.evidenceFiles)
          ..addColumns([_db.evidenceFiles.id])
          ..where(_db.evidenceFiles.inspectionId.equals(id));
        await (_db.delete(
          _db.evidenceContents,
        )..where((row) => row.fileId.isInQuery(files))).go();
        if (inspection.assignmentId case final assignment?) {
          await (_db.delete(
            _db.assignments,
          )..where((row) => row.id.equals(assignment))).go();
        }
        await _db
            .update(_db.downloads)
            .write(const DownloadsCompanion(version: Value(null)));
      });

  Future<void> markRefused(String id, String reason) => _write(
    id,
    InspectionsCompanion(
      delivery: const Value(Delivery.refused),
      refusal: Value(reason),
    ),
  );

  Future<void> tryAgain(String id) =>
      (_db.update(_db.inspections)..where(
            (row) =>
                row.id.equals(id) & row.delivery.equalsValue(Delivery.refused),
          ))
          .write(
            const InspectionsCompanion(
              delivery: Value(Delivery.waiting),
              refusal: Value(null),
            ),
          );

  Future<void> forgetSent(DateTime before) =>
      (_db.delete(_db.inspections)..where(
            (row) =>
                row.delivery.equalsValue(Delivery.sent) &
                row.sentAt.isSmallerThanValue(before),
          ))
          .go();

  Stream<List<SentInspection>> watchSent(String technicianId) {
    final query =
        _db.select(_db.inspections).join([
            innerJoin(
              _db.equipmentTable,
              _db.equipmentTable.id.equalsExp(_db.inspections.equipmentId),
            ),
            leftOuterJoin(
              _db.reviews,
              _db.reviews.inspectionId.equalsExp(_db.inspections.id),
            ),
          ])
          ..where(
            _db.inspections.technicianId.equals(technicianId) &
                _db.inspections.delivery.equalsValue(Delivery.sent),
          )
          ..orderBy([OrderingTerm.desc(_db.inspections.sentAt)]);
    return query.map((row) {
      final inspection = row.readTable(_db.inspections);
      final equipment = row.readTable(_db.equipmentTable);
      return SentInspection(
        id: inspection.id,
        code: equipment.code,
        name: equipment.name,
        result: inspection.result!,
        sentAt: inspection.sentAt!.toLocal(),
        review: row.readTableOrNull(_db.reviews),
      );
    }).watch();
  }

  Future<void> _write(String id, InspectionsCompanion change) => (_db.update(
    _db.inspections,
  )..where((row) => row.id.equals(id))).write(change);
}
