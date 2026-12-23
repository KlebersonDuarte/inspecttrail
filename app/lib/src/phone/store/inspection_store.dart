import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../evidence/device_key.dart';
import '../inspection/document.dart';
import '../inspection/rules.dart';
import 'phone_database.dart';

const maximumPhotosOfItem = 5;
const maximumPhotos = 40;

class WorkItem {
  WorkItem({
    required this.equipment,
    required this.site,
    this.version,
    this.items = const [],
    this.assignment,
    this.inspection,
    this.answers = const {},
    this.files = const [],
    this.receipt,
    this.previous,
    this.review,
  });

  final Equipment equipment;
  final Site site;

  /// Missing when the checklist of this equipment was never published.
  final ChecklistVersion? version;
  final List<ChecklistItem> items;
  final Assignment? assignment;
  final Inspection? inspection;
  final Map<String, Answer> answers;
  final List<EvidenceFile> files;

  /// The number that the server gave when it received the inspection.
  final int? receipt;

  /// The last one that this person finished on the same equipment.
  final Inspection? previous;

  final Review? review;

  String get key => assignment?.id ?? inspection?.id ?? equipment.id;

  /// The returned inspection that this work answers.
  String? get correctionOf => switch (inspection) {
    final inspection? => inspection.correctionOf,
    null => assignment?.correctionOf,
  };

  String? get returnReason => switch (inspection) {
    final inspection? => inspection.returnReason,
    null => assignment?.reason,
  };

  WorkItem withInspection(Inspection inspection) => WorkItem(
    equipment: equipment,
    site: site,
    version: version,
    items: items,
    assignment: assignment,
    inspection: inspection,
    answers: answers,
    files: files,
    receipt: receipt,
  );

  late final assessment = Assessment(items, answers, {
    for (final file in files) ?file.itemId,
  });

  List<EvidenceFile> photosOf(String itemId) => [
    for (final file in files)
      if (file.itemId == itemId) file,
  ];

  int get photoCount =>
      files.where((file) => file.kind == FileKind.photo).length;

  EvidenceFile? get signature =>
      files.where((file) => file.kind == FileKind.siteSignature).firstOrNull;

  bool get isSigned =>
      signature != null || inspection?.signatureAbsence != null;

  /// A draft that was left behind, and would answer for the current assignment.
  bool get startedForAnother => switch ((inspection, assignment)) {
    (Inspection(finishedAt: null, assignmentId: final own?), final current?) =>
      own != current.id,
    _ => false,
  };

  bool get canStart => equipment.available && items.isNotEmpty;

  DateTime? get dueOn => switch (assignment) {
    final assignment? => DateTime.parse(assignment.dueOn),
    _ => null,
  };
}

class Work {
  Work(Iterable<WorkItem> items)
    : open = [
        for (final item in items)
          if (item.inspection?.finishedAt == null) item,
      ]..sort(_byUrgency),
      waiting = _finished(items, Delivery.waiting),
      refused = _finished(items, Delivery.refused);

  final List<WorkItem> open;
  final List<WorkItem> waiting;
  final List<WorkItem> refused;

  Iterable<WorkItem> get drafts =>
      open.where((item) => item.inspection != null);

  int get unsent => waiting.length + refused.length + drafts.length;

  bool get isEmpty => open.isEmpty && waiting.isEmpty && refused.isEmpty;

  static List<WorkItem> _finished(
    Iterable<WorkItem> items,
    Delivery delivery,
  ) => [
    for (final item in items)
      if (item.inspection case Inspection(finishedAt: _?, delivery: final own)
          when own == delivery)
        item,
  ]..sort(_newestFirst);

  /// What was already started comes first, so an interruption is easy to resume.
  static int _byUrgency(WorkItem a, WorkItem b) {
    if ((a.inspection == null) != (b.inspection == null)) {
      return a.inspection == null ? 1 : -1;
    }
    final byDate = (a.assignment?.dueOn ?? '').compareTo(
      b.assignment?.dueOn ?? '',
    );
    return byDate != 0 ? byDate : a.equipment.code.compareTo(b.equipment.code);
  }

  static int _newestFirst(WorkItem a, WorkItem b) =>
      b.inspection!.finishedAt!.compareTo(a.inspection!.finishedAt!);
}

class SealedInspection {
  const SealedInspection({
    required this.document,
    required this.seal,
    required this.deviceKey,
  });

  final Uint8List document;
  final Uint8List seal;
  final Uint8List deviceKey;
}

class PhotoLimitException implements Exception {
  const PhotoLimitException();
}

class InspectionStore {
  const InspectionStore(this._db, this._key);

  final PhoneDatabase _db;
  final DeviceKey _key;

  Stream<Work> watchWork(String technicianId) =>
      _watch(() => _loadWork(technicianId));

  /// The same equipment can wait for an inspection and for a correction.
  Stream<WorkItem?> watchEquipment(
    String equipmentId,
    String technicianId, {
    String? assignmentId,
  }) => _watch(() => _loadEquipment(equipmentId, technicianId, assignmentId));

  Stream<WorkItem?> watchInspection(String id, String technicianId) =>
      _watch(() async {
        final inspection =
            await (_db.select(_db.inspections)..where(
                  (row) =>
                      row.id.equals(id) & row.technicianId.equals(technicianId),
                ))
                .getSingleOrNull();
        return inspection == null
            ? null
            : _describe(
                inspection.equipmentId,
                inspection: inspection,
                assignment: await _assignmentOf(inspection),
              );
      });

  Future<Equipment?> findByCode(String code) =>
      (_db.select(_db.equipmentTable)
            ..where((row) => row.code.equals(code))
            ..orderBy([(row) => OrderingTerm.desc(row.available)])
            ..limit(1))
          .getSingleOrNull();

  /// Continues the draft of this equipment, if there is one.
  Future<String> start(
    String equipmentId,
    String technicianId,
    DateTime now, {
    String? assignmentId,
  }) => _db.transaction(() async {
    final item = (await _loadEquipment(
      equipmentId,
      technicianId,
      assignmentId,
    ))!;
    if (item.inspection case final draft?) return draft.id;
    final inspection = Inspection(
      id: const Uuid().v4(),
      technicianId: technicianId,
      equipmentId: equipmentId,
      versionId: item.version!.id,
      assignmentId: item.assignment?.id,
      startedAt: now,
      delivery: Delivery.waiting,
      correctionOf: item.assignment?.correctionOf,
      returnReason: item.assignment?.reason,
    );
    await _db.into(_db.inspections).insert(inspection);
    return inspection.id;
  });

  /// The site signed the old answers for the old assignment.
  Future<void> continueForAssignment(String id) => _db.transaction(() async {
    final inspection = await _requireDraft(id);
    final assignment = await _assignmentOf(inspection);
    await _dropSignature(inspection);
    await _change(
      id,
      InspectionsCompanion(
        assignmentId: Value(assignment?.id ?? inspection.assignmentId),
        signatureAbsence: const Value(null),
      ),
    );
  });

  Future<String> startAgain(String id, DateTime now) =>
      _db.transaction(() async {
        final inspection = await _requireDraft(id);
        final assignment = await _assignmentOf(inspection);
        await discard(id);
        return start(
          inspection.equipmentId,
          inspection.technicianId,
          now,
          assignmentId: assignment?.id,
        );
      });

  /// Tells if the signature of the site was dropped, because it was given to
  /// other answers.
  Future<bool> saveAnswer(Answer answer) => _db.transaction(() async {
    final inspection = await _requireDraft(answer.inspectionId);
    final previous =
        await (_db.select(_db.answers)..where(
              (row) =>
                  row.inspectionId.equals(answer.inspectionId) &
                  row.itemId.equals(answer.itemId),
            ))
            .getSingleOrNull();
    if (previous == answer) return false;
    await _db.into(_db.answers).insertOnConflictUpdate(answer);
    return _dropSignature(inspection);
  });

  Future<bool> addPhoto(
    String inspectionId,
    String itemId,
    Uint8List content,
    DateTime now,
  ) => _db.transaction(() async {
    final inspection = await _requireDraft(inspectionId);
    final photos =
        await (_db.select(_db.evidenceFiles)..where(
              (row) =>
                  row.inspectionId.equals(inspectionId) &
                  row.kind.equalsValue(FileKind.photo),
            ))
            .get();
    if (photos.length >= maximumPhotos ||
        photos.where((file) => file.itemId == itemId).length >=
            maximumPhotosOfItem) {
      throw const PhotoLimitException();
    }
    await _addFile(inspectionId, FileKind.photo, content, now, itemId: itemId);
    return _dropSignature(inspection);
  });

  Future<bool> removePhoto(String inspectionId, String fileId) =>
      _db.transaction(() async {
        final inspection = await _requireDraft(inspectionId);
        await (_db.delete(_db.evidenceFiles)..where(
              (row) =>
                  row.id.equals(fileId) & row.inspectionId.equals(inspectionId),
            ))
            .go();
        return _dropSignature(inspection);
      });

  Future<void> sign(
    String inspectionId,
    String name,
    Uint8List drawing,
    DateTime now,
  ) => _db.transaction(() async {
    await _dropSignature(await _requireDraft(inspectionId));
    await _addFile(inspectionId, FileKind.siteSignature, drawing, now);
    await _change(
      inspectionId,
      InspectionsCompanion(
        signerName: Value(name),
        signatureAbsence: const Value(null),
      ),
    );
  });

  Future<void> explainAbsence(String inspectionId, String reason) =>
      _db.transaction(() async {
        await _dropSignature(await _requireDraft(inspectionId));
        await _change(
          inspectionId,
          InspectionsCompanion(signatureAbsence: Value(reason)),
        );
      });

  Future<Uint8List?> contentOf(String fileId) =>
      (_db.select(_db.evidenceContents)
            ..where((row) => row.fileId.equals(fileId)))
          .map((row) => row.content)
          .getSingleOrNull();

  Future<void> _addFile(
    String inspectionId,
    FileKind kind,
    Uint8List content,
    DateTime now, {
    String? itemId,
  }) async {
    final id = const Uuid().v4();
    await _db
        .into(_db.evidenceFiles)
        .insert(
          EvidenceFile(
            id: id,
            inspectionId: inspectionId,
            itemId: itemId,
            kind: kind,
            size: content.length,
            sha256: fingerprint(content),
            createdAt: now,
          ),
        );
    await _db
        .into(_db.evidenceContents)
        .insert(EvidenceContent(fileId: id, content: content));
  }

  Future<bool> _dropSignature(Inspection inspection) async {
    if (inspection.signerName == null) return false;
    await (_db.delete(_db.evidenceFiles)..where(
          (row) =>
              row.inspectionId.equals(inspection.id) &
              row.kind.equalsValue(FileKind.siteSignature),
        ))
        .go();
    await _change(
      inspection.id,
      const InspectionsCompanion(signerName: Value(null)),
    );
    return true;
  }

  Future<InspectionResult> finish(String id, DateTime now) =>
      _db.transaction(() async {
        final inspection = await _requireDraft(id);
        final item = await _describe(
          inspection.equipmentId,
          inspection: inspection,
        );
        final assessment = item!.assessment;
        if (!assessment.isComplete || !item.isSigned) {
          throw StateError('The inspection still has something missing.');
        }
        final finished = inspection.copyWith(
          finishedAt: Value(now),
          result: Value(assessment.result),
          assignmentId: Value(
            inspection.assignmentId ?? (await _assignmentOf(inspection))?.id,
          ),
        );
        await _seal(item.withInspection(finished));
        return assessment.result;
      });

  static const _beforeSignatures =
      'Finished before this app collected signatures.';

  /// An older version of the application finished inspections without a seal.
  ///
  /// It also accepted failures without the photo that the server asks for. Such
  /// an inspection goes back to the technician, and there is nothing to send.
  Future<SealedInspection?> sealed(String id) => _db.transaction(() async {
    final inspection = await _inspection(id);
    if (inspection.seal == null ||
        inspection.signatureAbsence == _beforeSignatures) {
      final item = await _describe(
        inspection.equipmentId,
        inspection: inspection,
      );
      if (item!.assessment.withoutPhoto.isNotEmpty &&
          !await _hasDraft(inspection)) {
        await _returnToDraft(inspection);
        return null;
      }
    }
    if (inspection case Inspection(
      :final document?,
      :final seal?,
      :final deviceKey?,
    )) {
      return SealedInspection(
        document: document,
        seal: seal,
        deviceKey: deviceKey,
      );
    }
    final unsealed = inspection.copyWith(
      signatureAbsence: const Value(_beforeSignatures),
    );
    final item = await _describe(unsealed.equipmentId, inspection: unsealed);
    return _seal(item!);
  });

  Future<bool> _hasDraft(Inspection inspection) async =>
      await (_db.select(_db.inspections)..where(
            (row) =>
                row.technicianId.equals(inspection.technicianId) &
                row.equipmentId.equals(inspection.equipmentId) &
                row.correctionOf.equalsNullable(inspection.correctionOf) &
                row.finishedAt.isNull(),
          ))
          .getSingleOrNull() !=
      null;

  Future<void> _returnToDraft(Inspection inspection) => _change(
    inspection.id,
    const InspectionsCompanion(
      finishedAt: Value(null),
      result: Value(null),
      document: Value(null),
      seal: Value(null),
      deviceKey: Value(null),
      refusal: Value(null),
      signatureAbsence: Value(null),
      delivery: Value(Delivery.waiting),
    ),
  );

  Future<SealedInspection> _seal(WorkItem work) async {
    final inspection = work.inspection!;
    final deviceKey = await _key.publicKey(inspection.technicianId);
    final document = writeDocument(work, deviceKey);
    final seal = await _key.sign(
      inspection.technicianId,
      publicKey: deviceKey,
      content: document,
    );
    await _db
        .update(_db.inspections)
        .replace(
          inspection.copyWith(
            document: Value(document),
            seal: Value(seal),
            deviceKey: Value(deviceKey),
          ),
        );
    return SealedInspection(
      document: document,
      seal: seal,
      deviceKey: deviceKey,
    );
  }

  Future<void> _change(String id, InspectionsCompanion change) => (_db.update(
    _db.inspections,
  )..where((row) => row.id.equals(id))).write(change);

  Future<void> discard(String id) => _db.transaction(() async {
    await _requireDraft(id);
    await (_db.delete(_db.inspections)..where((row) => row.id.equals(id))).go();
  });

  Future<Inspection> _inspection(String id) => (_db.select(
    _db.inspections,
  )..where((row) => row.id.equals(id))).getSingle();

  Future<Inspection> _requireDraft(String id) async {
    final inspection = await _inspection(id);
    if (inspection.finishedAt != null) {
      throw StateError('A finished inspection does not change.');
    }
    return inspection;
  }

  /// Only an inspection on its way hides its assignment. After a refusal the
  /// equipment still has to be inspected.
  Future<Work> _loadWork(String technicianId) async {
    final inspections =
        await (_db.select(_db.inspections)..where(
              (row) =>
                  row.technicianId.equals(technicianId) &
                  row.delivery.equalsValue(Delivery.sent).not(),
            ))
            .get();
    final assignments = await (_db.select(
      _db.assignments,
    )..where((row) => row.technicianId.equals(technicianId))).get();

    final items = <WorkItem>[];
    for (final inspection in inspections) {
      final assignment = inspection.finishedAt == null
          ? assignments
                .where(
                  (item) =>
                      item.equipmentId == inspection.equipmentId &&
                      item.correctionOf == inspection.correctionOf,
                )
                .firstOrNull
          : null;
      items.add(
        (await _describe(
          inspection.equipmentId,
          inspection: inspection,
          assignment: assignment,
        ))!,
      );
    }
    final started = {
      for (final item in items) ?item.assignment?.id,
      for (final inspection in inspections)
        if (inspection.finishedAt != null &&
            inspection.delivery == Delivery.waiting)
          ?inspection.assignmentId,
    };
    for (final assignment in assignments) {
      if (started.contains(assignment.id)) continue;
      items.add(
        (await _describe(assignment.equipmentId, assignment: assignment))!,
      );
    }
    return Work(items);
  }

  Future<WorkItem?> _loadEquipment(
    String equipmentId,
    String technicianId,
    String? assignmentId,
  ) async {
    final own = (await _loadWork(technicianId)).open
        .where((item) => item.equipment.id == equipmentId);
    final open =
        own.where((item) => item.assignment?.id == assignmentId).firstOrNull ??
        own.firstOrNull;
    if (open?.inspection != null) return open;
    final returned = open?.correctionOf;
    final previous =
        await (_db.select(_db.inspections)
              ..where(
                (row) =>
                    row.technicianId.equals(technicianId) &
                    row.equipmentId.equals(equipmentId) &
                    row.finishedAt.isNotNull() &
                    (returned == null
                        ? const Constant(true)
                        : row.id.equals(returned)),
              )
              ..orderBy([(row) => OrderingTerm.desc(row.finishedAt)])
              ..limit(1))
            .getSingleOrNull();
    return _describe(
      equipmentId,
      assignment: open?.assignment,
      previous: previous,
    );
  }

  Future<Assignment?> _assignmentOf(Inspection inspection) =>
      (_db.select(_db.assignments)..where(
            (row) =>
                row.technicianId.equals(inspection.technicianId) &
                row.equipmentId.equals(inspection.equipmentId) &
                row.correctionOf.equalsNullable(inspection.correctionOf),
          ))
          .getSingleOrNull();

  Future<WorkItem?> _describe(
    String equipmentId, {
    Inspection? inspection,
    Assignment? assignment,
    Inspection? previous,
  }) async {
    final equipment = await (_db.select(
      _db.equipmentTable,
    )..where((row) => row.id.equals(equipmentId))).getSingleOrNull();
    if (equipment == null) return null;
    final site = await (_db.select(
      _db.sites,
    )..where((row) => row.id.equals(equipment.siteId))).getSingle();
    final version =
        await (_db.select(_db.checklistVersions)..where(
              (row) => inspection == null
                  ? row.checklistId.equals(equipment.checklistId) &
                        row.current.equals(true)
                  : row.id.equals(inspection.versionId),
            ))
            .getSingleOrNull();
    final items = version == null
        ? const <ChecklistItem>[]
        : await (_db.select(_db.checklistItems)
                ..where((row) => row.versionId.equals(version.id))
                ..orderBy([(row) => OrderingTerm.asc(row.position)]))
              .get();
    final answers = inspection == null
        ? const <Answer>[]
        : await (_db.select(
            _db.answers,
          )..where((row) => row.inspectionId.equals(inspection.id))).get();
    final files = inspection == null
        ? const <EvidenceFile>[]
        : await (_db.select(_db.evidenceFiles)
                ..where((row) => row.inspectionId.equals(inspection.id))
                ..orderBy([(row) => OrderingTerm.asc(row.rowId)]))
              .get();
    final receipt = inspection == null
        ? null
        : await (_db.select(_db.receipts)
                ..where((row) => row.inspectionId.equals(inspection.id)))
              .getSingleOrNull();
    final review = inspection == null
        ? null
        : await (_db.select(_db.reviews)
                ..where((row) => row.inspectionId.equals(inspection.id)))
              .getSingleOrNull();
    return WorkItem(
      equipment: equipment,
      site: site,
      version: version,
      items: items,
      assignment: assignment,
      inspection: inspection,
      answers: {for (final answer in answers) answer.itemId: answer},
      files: files,
      receipt: receipt?.sequence,
      previous: previous,
      review: review,
    );
  }

  Stream<T> _watch<T>(Future<T> Function() load) => _db
      .customSelect(
        'SELECT 1',
        readsFrom: {
          _db.equipmentTable,
          _db.sites,
          _db.checklistVersions,
          _db.assignments,
          _db.inspections,
          _db.answers,
          _db.evidenceFiles,
          _db.receipts,
          _db.reviews,
        },
      )
      .watch()
      .asyncMap((_) => load());
}
