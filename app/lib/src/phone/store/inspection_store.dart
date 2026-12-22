import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../inspection/rules.dart';
import 'phone_database.dart';

class WorkItem {
  const WorkItem({
    required this.equipment,
    required this.site,
    this.version,
    this.items = const [],
    this.assignment,
    this.inspection,
    this.answers = const {},
  });

  final Equipment equipment;
  final Site site;

  /// Missing when the checklist of this equipment was never published.
  final ChecklistVersion? version;
  final List<ChecklistItem> items;
  final Assignment? assignment;
  final Inspection? inspection;
  final Map<String, Answer> answers;

  Assessment get assessment => Assessment(items, answers);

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
      finished = [
        for (final item in items)
          if (item.inspection?.finishedAt != null) item,
      ]..sort(_newestFirst);

  final List<WorkItem> open;
  final List<WorkItem> finished;

  Iterable<WorkItem> get drafts =>
      open.where((item) => item.inspection != null);

  bool get isEmpty => open.isEmpty && finished.isEmpty;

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

class InspectionStore {
  const InspectionStore(this._db);

  final PhoneDatabase _db;

  Stream<Work> watchWork(String technicianId) =>
      _watch(() => _loadWork(technicianId));

  Stream<WorkItem?> watchEquipment(String equipmentId, String technicianId) =>
      _watch(() => _loadEquipment(equipmentId, technicianId));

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
  Future<String> start(String equipmentId, String technicianId, DateTime now) =>
      _db.transaction(() async {
        final item = (await _loadEquipment(equipmentId, technicianId))!;
        if (item.inspection case final draft?) return draft.id;
        final inspection = Inspection(
          id: const Uuid().v4(),
          technicianId: technicianId,
          equipmentId: equipmentId,
          versionId: item.version!.id,
          assignmentId: item.assignment?.id,
          startedAt: now,
        );
        await _db.into(_db.inspections).insert(inspection);
        return inspection.id;
      });

  Future<void> saveAnswer(Answer answer) => _db.transaction(() async {
    await _requireDraft(answer.inspectionId);
    await _db.into(_db.answers).insertOnConflictUpdate(answer);
  });

  Future<InspectionResult> finish(String id, DateTime now) =>
      _db.transaction(() async {
        final inspection = await _requireDraft(id);
        final item = await _describe(
          inspection.equipmentId,
          inspection: inspection,
        );
        final assessment = item!.assessment;
        if (!assessment.isComplete) {
          throw StateError('The inspection still has unanswered items.');
        }
        await (_db.update(
          _db.inspections,
        )..where((row) => row.id.equals(id))).write(
          InspectionsCompanion(
            finishedAt: Value(now),
            result: Value(assessment.result),
            assignmentId: Value(
              (await _assignmentOf(inspection))?.id ?? inspection.assignmentId,
            ),
          ),
        );
        return assessment.result;
      });

  Future<void> discard(String id) => _db.transaction(() async {
    await _requireDraft(id);
    await (_db.delete(_db.inspections)..where((row) => row.id.equals(id))).go();
  });

  Future<Inspection> _requireDraft(String id) async {
    final inspection = await (_db.select(
      _db.inspections,
    )..where((row) => row.id.equals(id))).getSingle();
    if (inspection.finishedAt != null) {
      throw StateError('A finished inspection does not change.');
    }
    return inspection;
  }

  Future<Work> _loadWork(String technicianId) async {
    final inspections = await (_db.select(
      _db.inspections,
    )..where((row) => row.technicianId.equals(technicianId))).get();
    final assignments = await (_db.select(
      _db.assignments,
    )..where((row) => row.technicianId.equals(technicianId))).get();

    final items = <WorkItem>[];
    for (final inspection in inspections) {
      final assignment = inspection.finishedAt == null
          ? assignments
                .where((item) => item.equipmentId == inspection.equipmentId)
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
        if (inspection.finishedAt != null) ?inspection.assignmentId,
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
  ) async {
    final work = await _loadWork(technicianId);
    return work.open
            .where((item) => item.equipment.id == equipmentId)
            .firstOrNull ??
        await _describe(equipmentId);
  }

  Future<Assignment?> _assignmentOf(Inspection inspection) =>
      (_db.select(_db.assignments)..where(
            (row) =>
                row.technicianId.equals(inspection.technicianId) &
                row.equipmentId.equals(inspection.equipmentId),
          ))
          .getSingleOrNull();

  Future<WorkItem?> _describe(
    String equipmentId, {
    Inspection? inspection,
    Assignment? assignment,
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
    return WorkItem(
      equipment: equipment,
      site: site,
      version: version,
      items: items,
      assignment: assignment,
      inspection: inspection,
      answers: {for (final answer in answers) answer.itemId: answer},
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
        },
      )
      .watch()
      .asyncMap((_) => load());
}
