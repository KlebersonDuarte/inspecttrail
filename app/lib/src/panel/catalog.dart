import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../dates.dart';
import '../design/palette.dart';
import '../session/session.dart';
import 'models.dart';

class Catalog {
  const Catalog({
    required this.sites,
    required this.equipment,
    required this.checklists,
    required this.technicians,
    required this.assignments,
  });

  final List<Site> sites;
  final List<Equipment> equipment;
  final List<ChecklistSummary> checklists;
  final List<Technician> technicians;
  final List<Assignment> assignments;

  Equipment? equipmentWith(String id) =>
      equipment.where((item) => item.id == id).firstOrNull;

  Site siteOf(Equipment equipment) =>
      sites.firstWhere((site) => site.id == equipment.siteId);

  Equipment equipmentOf(Assignment assignment) =>
      equipment.firstWhere((item) => item.id == assignment.equipmentId);

  /// A correction does not take the place of the next inspection.
  Assignment? assignmentOf(Equipment equipment) => assignments
      .where((item) => item.equipmentId == equipment.id && !item.isCorrection)
      .firstOrNull;

  List<Assignment> correctionsOf(Equipment equipment) => [
    for (final item in assignments)
      if (item.equipmentId == equipment.id && item.isCorrection) item,
  ];

  Assignment? assignmentWith(String id) =>
      assignments.where((item) => item.id == id).firstOrNull;

  ChecklistSummary checklistOf(Equipment equipment) =>
      checklists.firstWhere((item) => item.id == equipment.checklistId);

  Color tapeOf(Site site) =>
      Palette.tapes[sites.indexOf(site) % Palette.tapes.length];

  Technician technicianOf(Assignment assignment) =>
      technicians.firstWhere((item) => item.id == assignment.technicianId);

  bool canAssign(Equipment equipment) =>
      equipment.active &&
      assignmentOf(equipment) == null &&
      checklistOf(equipment).publishedVersion != null;

  Catalog withAssignments(List<Assignment> assignments) => Catalog(
    sites: sites,
    equipment: equipment,
    checklists: checklists,
    technicians: technicians,
    assignments: assignments,
  );
}

final catalogProvider = AsyncNotifierProvider<CatalogController, Catalog>(
  CatalogController.new,
  retry: (_, _) => null,
);

class CatalogController extends AsyncNotifier<Catalog> {
  int _turn = 0;

  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<Catalog> build() {
    ref.watch(signedInUserProvider);
    return guardSession(ref, _load);
  }

  /// An older list that arrives late does not replace a newer one.
  Future<void> refresh() async {
    final turn = ++_turn;
    final read = await guardSession(ref, _load);
    if (ref.mounted && turn == _turn) state = AsyncData(read);
  }

  Future<void> assign(
    Equipment equipment,
    String technicianId,
    DateTime dueOn,
  ) => _change(
    () => _api.post('/assignments', {
      'equipmentId': equipment.id,
      'technicianId': technicianId,
      'dueOn': isoDate(dueOn),
    }, _ignore),
  );

  /// The tag moves at once and goes back if the server refuses. Tells if the
  /// inspection of that technician had already arrived.
  Future<bool> move(
    Assignment assignment,
    String technicianId,
    DateTime dueOn,
  ) async {
    final before = state.requireValue;
    _turn++;
    state = AsyncData(
      before.withAssignments([
        for (final other in before.assignments)
          other.id == assignment.id ? other.moveTo(technicianId, dueOn) : other,
      ]),
    );
    try {
      return await _change(
        () => _api.patch('/assignments/${assignment.id}', {
          if (technicianId != assignment.technicianId)
            'technicianId': technicianId,
          if (dueOn != assignment.dueOn) 'dueOn': isoDate(dueOn),
        }, _isCompleted),
      );
    } on Object {
      if (!ref.mounted) rethrow;
      final now = state.requireValue;
      state = AsyncData(
        now.withAssignments([
          for (final other in now.assignments)
            other.id == assignment.id ? assignment : other,
        ]),
      );
      // Without an answer, the server may still have moved it.
      unawaited(refreshQuietly());
      rethrow;
    }
  }

  Future<void> cancel(Assignment assignment) => _change(
    () => _api.post('/assignments/${assignment.id}/cancel', const {}, _ignore),
  );

  /// Tells if the inspection had already arrived, and so there is nothing left
  /// to do.
  Future<bool> reopen(Assignment assignment) => _change(
    () => _api.post(
      '/assignments/${assignment.id}/reopen',
      const {},
      _isCompleted,
    ),
  );

  Future<void> askAgain(String assignmentId) => _change(
    () => _api.post('/assignments/$assignmentId/reopen', const {}, _ignore),
  );

  /// Only what the person changed is sent, so that it does not undo what
  /// someone else changed meanwhile.
  Future<void> saveSite(
    Site? before, {
    required String name,
    required String address,
  }) => _save('/sites', before?.id, {
    if (name != before?.name) 'name': name,
    if (address != before?.address) 'address': address,
  });

  Future<void> saveEquipment(
    Equipment? before, {
    required String name,
    required String siteId,
    required String checklistId,
  }) => _save('/equipment', before?.id, {
    if (name != before?.name) 'name': name,
    if (siteId != before?.siteId) 'siteId': siteId,
    if (checklistId != before?.checklistId) 'checklistId': checklistId,
  });

  Future<void> setActive(Equipment equipment, {required bool active}) =>
      _save('/equipment', equipment.id, {'active': active});

  Future<Checklist> createChecklist(String name) => _change(
    () => _api.post('/checklists', {
      'name': name,
    }, (json) => Checklist.fromJson(json! as Json)),
  );

  Future<void> _save(String path, String? id, Json body) async {
    if (body.isEmpty) return;
    await _change(
      () => id == null
          ? _api.post(path, body, _ignore)
          : _api.patch('$path/$id', body, _ignore),
    );
  }

  Future<T> _change<T>(Future<T> Function() request) =>
      guardSession(ref, () async {
        final T result;
        try {
          result = await request();
        } on RefusedException {
          unawaited(refreshQuietly());
          rethrow;
        }
        await refreshQuietly();
        return result;
      });

  Future<void> refreshQuietly() async {
    try {
      await refresh();
    } on Exception {
      return;
    }
  }

  Future<Catalog> _load() async {
    final sites = _api.get('/sites', (json) => listOf(json, Site.fromJson));
    final equipment = _api.get(
      '/equipment',
      (json) => listOf(json, Equipment.fromJson),
    );
    final checklists = _api.get(
      '/checklists',
      (json) => listOf(json, ChecklistSummary.fromJson),
    );
    final users = _api.get(
      '/users',
      (json) => listOf(json, Technician.fromJson),
    );
    final assignments = _api.get(
      '/assignments?status=open',
      (json) => listOf(json, Assignment.fromJson),
    );
    await Future.wait([sites, equipment, checklists, users, assignments]);
    return _consistent(
      Catalog(
        sites: await sites,
        equipment: await equipment,
        checklists: await checklists,
        technicians: [
          for (final user in await users)
            if (user.role == 'technician') user,
        ],
        assignments: await assignments,
      ),
    );
  }

  /// The lists come from separate requests, so one can be older than another.
  static Catalog _consistent(Catalog read) {
    final sites = {for (final item in read.sites) item.id};
    final checklists = {for (final item in read.checklists) item.id};
    final technicians = {for (final item in read.technicians) item.id};
    final equipment = [
      for (final item in read.equipment)
        if (sites.contains(item.siteId) &&
            checklists.contains(item.checklistId))
          item,
    ];
    final known = {for (final item in equipment) item.id};
    return Catalog(
      sites: read.sites,
      equipment: equipment,
      checklists: read.checklists,
      technicians: read.technicians,
      assignments: [
        for (final item in read.assignments)
          if (known.contains(item.equipmentId) &&
              technicians.contains(item.technicianId))
            item,
      ],
    );
  }

  static void _ignore(Object? _) {}

  static bool _isCompleted(Object? json) =>
      (json! as Json)['status'] == 'completed';
}

final checklistProvider = AsyncNotifierProvider.autoDispose
    .family<ChecklistController, Checklist, String>(
      ChecklistController.new,
      retry: (_, _) => null,
    );

class ChecklistController extends AsyncNotifier<Checklist> {
  ChecklistController(this.id);

  final String id;

  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<Checklist> build() => guardSession(ref, _read);

  Future<void> saveDraft(
    int version,
    List<ChecklistItem> items, {
    bool replaces = false,
  }) {
    final known = state.requireValue;
    return _change(() async {
      final before = replaces ? await _read() : known;
      return _api.put('/checklists/$id/draft', {
        'version': version,
        'revision': before.draftRevision,
        'items': items,
      }, _parse);
    });
  }

  Future<void> publish(int version) {
    final revision = state.requireValue.draftRevision;
    return _change(
      () => _api.post('/checklists/$id/publish', {
        'version': version,
        'revision': revision,
      }, _parse),
    );
  }

  /// Runs [before] only when the newer one arrived.
  Future<void> reload({required void Function() before}) async {
    final newer = await guardSession(ref, _read);
    if (!ref.mounted) return;
    before();
    state = AsyncData(newer);
  }

  Future<Checklist> _read() => _api.get('/checklists/$id', _parse);

  /// The person may already be at another checklist when the answer arrives.
  Future<void> _change(Future<Checklist> Function() request) async {
    final catalog = ref.read(catalogProvider.notifier);
    final changed = await guardSession(ref, request);
    if (ref.mounted) state = AsyncData(changed);
    await catalog.refreshQuietly();
  }

  static Checklist _parse(Object? json) => Checklist.fromJson(json! as Json);
}
