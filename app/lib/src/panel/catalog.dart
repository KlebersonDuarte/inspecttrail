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

  /// The tag moves at once and goes back if the server refuses.
  Future<void> move(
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
      await _change(
        () => _api.patch('/assignments/${assignment.id}', {
          if (technicianId != assignment.technicianId)
            'technicianId': technicianId,
          if (dueOn != assignment.dueOn) 'dueOn': isoDate(dueOn),
        }, _ignore),
      );
    } on Object {
      state = AsyncData(before);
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
      (json) => (json! as Json)['status'] == 'completed',
    ),
  );

  Future<void> askAgain(String assignmentId) => _change(
    () => _api.post('/assignments/$assignmentId/reopen', const {}, _ignore),
  );

  Future<void> saveSite(
    String? id, {
    required String name,
    required String address,
  }) => _save('/sites', id, {'name': name, 'address': address});

  Future<void> saveEquipment(
    String? id, {
    required String name,
    required String siteId,
    required String checklistId,
  }) => _save('/equipment', id, {
    'name': name,
    'siteId': siteId,
    'checklistId': checklistId,
  });

  Future<void> setActive(Equipment equipment, {required bool active}) =>
      _save('/equipment', equipment.id, {'active': active});

  Future<Checklist> createChecklist(String name) => _change(
    () => _api.post('/checklists', {
      'name': name,
    }, (json) => Checklist.fromJson(json! as Json)),
  );

  Future<void> _save(String path, String? id, Json body) => _change(
    () => id == null
        ? _api.post(path, body, _ignore)
        : _api.patch('$path/$id', body, _ignore),
  );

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
  Future<Checklist> build() =>
      guardSession(ref, () => _api.get('/checklists/$id', _parse));

  Future<void> saveDraft(int version, List<ChecklistItem> items) => _change(
    () => _api.put('/checklists/$id/draft', {
      'version': version,
      'items': items,
    }, _parse),
  );

  Future<void> publish(int version) => _change(
    () => _api.post('/checklists/$id/publish', {'version': version}, _parse),
  );

  Future<void> _change(Future<Checklist> Function() request) async {
    state = AsyncData(await guardSession(ref, request));
    await ref.read(catalogProvider.notifier).refreshQuietly();
  }

  static Checklist _parse(Object? json) => Checklist.fromJson(json! as Json);
}
