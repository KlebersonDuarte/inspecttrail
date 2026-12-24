import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../dates.dart';
import '../session/session.dart';
import 'catalog.dart';
import 'models.dart';
import 'review.dart';
import 'tickets.dart';

const _interval = Duration(seconds: 30);

/// Why an inspection needs the attention of the supervisor.
enum Flag {
  duplicateAssignment(
    'duplicate_assignment',
    'Done twice',
    'Another inspection had already completed this assignment. Both are kept.',
  ),
  cancelledAssignment(
    'cancelled_assignment',
    'Was cancelled',
    'The assignment was cancelled before this inspection arrived.',
  ),
  reassigned(
    'reassigned',
    'Was moved',
    'The assignment had been moved to another technician.',
  ),
  outdatedChecklist(
    'outdated_checklist',
    'Older checklist',
    'It was answered on a checklist that is no longer the current one.',
  ),
  inactiveEquipment(
    'inactive_equipment',
    'Inactive equipment',
    'The equipment was deactivated before this inspection arrived.',
  ),
  phoneClockAhead(
    'phone_clock_ahead',
    'Clock ahead',
    'The clock of the phone was ahead, so its times are not reliable.',
  ),
  phoneClockChanged(
    'phone_clock_changed',
    'Clock changed',
    'The clock of the phone changed during the inspection, so its times are '
        'not reliable.',
  ),
  other(
    '',
    'Needs attention',
    'Something unusual happened. Reload the panel to see the reason.',
  );

  const Flag(this.code, this.label, this.reason);

  final String code;
  final String label;
  final String reason;

  static Flag of(Object? code) =>
      values.firstWhere((flag) => flag.code == code, orElse: () => other);
}

class ReceivedInspection {
  ReceivedInspection.fromJson(Json json)
    : id = json['id']! as String,
      equipmentId = json['equipmentId']! as String,
      code = json['equipmentCode']! as String,
      name = json['equipmentName']! as String,
      site = json['siteName']! as String,
      technicianId = json['technicianId']! as String,
      technician = json['technicianName']! as String,
      failed = json['result'] == 'failed',
      startedAt = _moment(json['startedAt']),
      finishedAt = _moment(json['finishedAt']),
      submittedAt = _moment(json['submittedAt']),
      flags = [
        for (final code in json['flags']! as List<Object?>) Flag.of(code),
      ],
      correctionOf = json['correctionOf'] as String?,
      review = switch (json['review']) {
        final Json review => Review.fromJson(review),
        _ => null,
      };

  final String id;
  final String equipmentId;
  final String code;
  final String name;
  final String site;
  final String technicianId;
  final String technician;
  final bool failed;
  final DateTime startedAt;
  final DateTime finishedAt;
  final DateTime submittedAt;
  final List<Flag> flags;

  /// The returned inspection that this one answers.
  final String? correctionOf;
  final Review? review;

  static DateTime _moment(Object? text) =>
      DateTime.parse(text! as String).toLocal();
}

class ReceivedAnswer {
  ReceivedAnswer(Json? json, Json? item, this.photos, this.ticket)
    : prompt = (json ?? item)!['prompt']! as String,
      empty = json == null,
      value = json?['value'] as String?,
      unit = item?['unit'] as String?,
      minimum = item?['minimum'] as num?,
      maximum = item?['maximum'] as num?,
      isCheck = item?['kind'] == ItemKind.passFail.code,
      note = json?['note'] as String? ?? '',
      notApplicable = json?['notApplicable'] as bool? ?? false,
      failed = json?['failed'] as bool? ?? false;

  final String prompt;

  /// An optional item that the technician left without an answer.
  final bool empty;
  final String? value;
  final String? unit;
  final num? minimum;
  final num? maximum;
  final bool isCheck;
  final String note;
  final bool notApplicable;
  final bool failed;
  final List<String> photos;

  /// Only a critical failure has one.
  final FailureTicket? ticket;
}

/// The answers are on the server, but some photos did not arrive yet.
class ArrivingInspection {
  ArrivingInspection.fromJson(Json json)
    : id = json['id']! as String,
      code = json['equipmentCode']! as String,
      name = json['equipmentName']! as String,
      technician = json['technicianName']! as String,
      failed = json['result'] == 'failed',
      receivedAt = DateTime.parse(json['receivedAt']! as String).toLocal(),
      missingFiles = json['missingFiles']! as int,
      phoneBlocked = json['phoneBlocked']! as bool,
      technicianLeft = json['technicianInactive']! as bool;

  static const _patience = Duration(hours: 1);

  final String id;
  final String code;
  final String name;
  final String technician;
  final bool failed;
  final DateTime receivedAt;
  final int missingFiles;
  final bool phoneBlocked;
  final bool technicianLeft;

  bool isLate(DateTime now) => now.difference(receivedAt) > _patience;

  bool needsHelp(DateTime now) => phoneBlocked || technicianLeft || isLate(now);
}

enum SealState { whole, copyDiffers, broken }

/// What the server found when it checked the seal again.
class Seal {
  Seal.fromJson(Json json)
    : receipt = json['receipt']! as int,
      state = switch (json['problem']) {
        null => SealState.whole,
        'copy_changed' => SealState.copyDiffers,
        _ => SealState.broken,
      },
      problem = switch (json['problem']) {
        null || 'copy_changed' => null,
        'file_changed' =>
          'A photo or the signature of the site no longer matches what the '
              'phone sealed.',
        'receipt_missing' => 'The server lost the receipt of this inspection.',
        'server_key_unknown' =>
          'The receipt was signed with a key that this server does not use.',
        _ => 'The stored inspection no longer matches its seal.',
      };

  final int receipt;
  final SealState state;

  /// Why the seal is broken.
  final String? problem;
}

class InspectionDetails {
  factory InspectionDetails.fromJson(Json json) {
    final document = json['document'] as Json?;
    final signature = document?['siteSignature'] as Json?;
    return InspectionDetails._(
      summary: ReceivedInspection.fromJson(json['summary']! as Json),
      seal: Seal.fromJson(json['seal']! as Json),
      checklistVersion: (document?['checklist'] as Json?)?['number'] as int?,
      signer: signature?['name'] as String?,
      signatureId: signature?['fileId'] as String?,
      signatureAbsence: document?['siteSignatureAbsence'] as String?,
      answers: document == null ? null : _answers(json, document),
      correction: switch (json['correction']) {
        final Json correction => Correction.fromJson(correction),
        _ => null,
      },
    );
  }

  const InspectionDetails._({
    required this.summary,
    required this.checklistVersion,
    required this.seal,
    required this.signer,
    required this.signatureId,
    required this.signatureAbsence,
    required this.answers,
    required this.correction,
  });

  final ReceivedInspection summary;
  final int? checklistVersion;
  final Seal seal;
  final String? signer;
  final String? signatureId;
  final String? signatureAbsence;

  /// Every item of the checklist in its order. Missing when the document was
  /// damaged and cannot be read.
  final List<ReceivedAnswer>? answers;
  final Correction? correction;

  static List<ReceivedAnswer> _answers(Json json, Json document) {
    final items = listOf(
      json['items'],
      (item) => item,
    )..sort((a, b) => (a['position']! as int).compareTo(b['position']! as int));
    final answers = {
      for (final answer in listOf(document['answers'], (answer) => answer))
        answer['itemId']: answer,
    };
    final photos = <Object?, List<String>>{};
    for (final file in listOf(document['files'], (file) => file)) {
      photos.putIfAbsent(file['itemId'], () => []).add(file['id']! as String);
    }
    final tickets = {
      for (final ticket in listOf(json['tickets'], FailureTicket.fromJson))
        ticket.itemId: ticket,
    };
    return [
      for (final item in items)
        ReceivedAnswer(
          answers.remove(item['id']),
          item,
          photos[item['id']] ?? const [],
          tickets[item['id']],
        ),
      for (final MapEntry(:key, value: answer) in answers.entries)
        ReceivedAnswer(answer, null, photos[key] ?? const [], tickets[key]),
    ];
  }
}

class ReceivedList {
  const ReceivedList({
    required this.view,
    required this.items,
    required this.hasMore,
    this.arriving = const [],
    this.toReview = 0,
    this.current = true,
  });

  final ReviewView view;

  /// Newest first.
  final List<ReceivedInspection> items;
  final bool hasMore;
  final List<ArrivingInspection> arriving;

  /// How many wait for a decision, in every page.
  final int toReview;

  /// False when the last update did not work.
  final bool current;

  ReceivedList copyWith({
    List<ReceivedInspection>? items,
    bool? hasMore,
    bool? current,
  }) => ReceivedList(
    view: view,
    items: items ?? this.items,
    hasMore: hasMore ?? this.hasMore,
    arriving: arriving,
    toReview: toReview,
    current: current ?? this.current,
  );

  ReceivedList without(String id) => copyWith(
    items: [
      for (final item in items)
        if (item.id != id) item,
    ],
  );
}

final reviewViewProvider = NotifierProvider<ReviewViewController, ReviewView>(
  ReviewViewController.new,
);

class ReviewViewController extends Notifier<ReviewView> {
  @override
  ReviewView build() {
    ref.watch(signedInUserProvider);
    return ReviewView.waiting;
  }

  void show(ReviewView view) => state = view;
}

/// The board follows too, because the new list may already have inspections
/// that the board still shows as open work.
Future<void> showReceived(WidgetRef ref, ReviewView view) async {
  final catalog = ref.read(catalogProvider.notifier);
  if (view == ref.read(reviewViewProvider)) return;
  ref.read(reviewViewProvider.notifier).show(view);
  try {
    await ref.read(receivedProvider.future);
  } on Exception {
    return;
  }
  await catalog.refreshQuietly();
}

final receivedProvider =
    AsyncNotifierProvider<ReceivedController, ReceivedList>(
      ReceivedController.new,
      retry: (_, _) => null,
    );

/// Follows what the phones send while the panel is open.
class ReceivedController extends AsyncNotifier<ReceivedList> {
  bool _following = false;

  /// A list that was already on its way still has them.
  final _decided = <String>{};

  ApiClient get _api => ref.read(apiClientProvider);

  @override
  Future<ReceivedList> build() {
    final view = ref.watch(reviewViewProvider);
    if (ref.watch(signedInUserProvider) == null) {
      return Future.value(
        ReceivedList(view: view, items: const [], hasMore: false),
      );
    }
    final timer = Timer.periodic(_interval, (_) => unawaited(follow()));
    final lifecycle = AppLifecycleListener(onShow: () => unawaited(follow()));
    ref
      ..onDispose(timer.cancel)
      ..onDispose(lifecycle.dispose);
    return guardSession(ref, () => _newest(view));
  }

  /// Reads the first page again and keeps the older ones that are open.
  Future<void> follow() async {
    final view = ref.read(reviewViewProvider);
    if (state.value?.view != view || _following) return;
    final user = ref.read(signedInUserProvider);
    _following = true;
    try {
      final newest = await guardSession(ref, () => _newest(view));
      if (!_isCurrent(user, view)) return;
      final before = state.requireValue;
      final known = {for (final item in before.items) item.id};
      final changed =
          newest.toReview != before.toReview ||
          newest.items.any((item) => !known.contains(item.id));
      state = AsyncData(_joined(newest, before));
      if (changed) await ref.read(catalogProvider.notifier).refreshQuietly();
    } on Exception {
      if (_isCurrent(user, view)) {
        state = AsyncData(state.requireValue.copyWith(current: false));
      }
    } finally {
      _following = false;
    }
  }

  Future<void> loadMore() async {
    final view = ref.read(reviewViewProvider);
    final user = ref.read(signedInUserProvider);
    final last = state.requireValue.items.lastOrNull;
    final older = await guardSession(ref, () => _page(view, after: last?.id));
    if (!_isCurrent(user, view)) return;
    final latest = state.requireValue;
    state = AsyncData(
      latest.copyWith(
        items: _sorted([...latest.items, ...older.items]),
        hasMore: older.hasMore,
      ),
    );
  }

  Future<void> approve(String id) => _decide(id, 'approve', const {});

  /// Asks the technician for a correction.
  Future<void> giveBack(
    String id, {
    required String reason,
    required String technicianId,
    required DateTime dueOn,
  }) => _decide(id, 'return', {
    'reason': reason,
    'technicianId': technicianId,
    'dueOn': isoDate(dueOn),
  });

  /// Also when it is refused, because then someone else decided before.
  Future<void> _decide(String id, String decision, Json body) async {
    var decided = false;
    try {
      await guardSession(
        ref,
        () => _api.post(
          '/inspections/$id/$decision',
          body,
          (_) {},
          timeout: ApiClient.waitForFile,
        ),
      );
      decided = true;
    } on RefusedException catch (refusal) {
      decided = refusal.code == 'already_reviewed';
      rethrow;
    } finally {
      if (ref.mounted) {
        ref.invalidate(receivedDetailsProvider(id));
        if (state.value case final list?
            when decided && list.view == ReviewView.waiting) {
          _decided.add(id);
          state = AsyncData(list.without(id));
        }
        unawaited(follow());
      }
    }
  }

  Future<void> stopWaiting(String id) => _changeWaiting(id, 'stop-waiting');

  Future<void> waitAgain(String id) => _changeWaiting(id, 'wait-again');

  Future<void> _changeWaiting(String id, String change) async {
    try {
      await guardSession(
        ref,
        () => _api.post('/inspections/$id/$change', const {}, (_) {}),
      );
    } finally {
      if (ref.mounted) await follow();
    }
  }

  /// An answer for someone who already left is not shown to the next person.
  bool _isCurrent(String? user, ReviewView view) =>
      ref.mounted &&
      ref.read(signedInUserProvider) == user &&
      ref.read(reviewViewProvider) == view;

  /// What the first page covers is replaced, so what left it disappears. Older
  /// pages stay only when nothing can be missing between them.
  static ReceivedList _joined(ReceivedList newest, ReceivedList before) {
    if (!newest.hasMore) return newest;
    final known = {for (final item in before.items) item.id};
    if (!newest.items.any((item) => known.contains(item.id))) return newest;
    final oldest = newest.items.last.submittedAt;
    final older = [
      for (final item in before.items)
        if (item.submittedAt.isBefore(oldest)) item,
    ];
    return older.isEmpty
        ? newest
        : newest.copyWith(
            items: _sorted([...newest.items, ...older]),
            hasMore: before.hasMore,
          );
  }

  static List<ReceivedInspection> _sorted(List<ReceivedInspection> items) =>
      {for (final item in items) item.id: item}.values.toList()
        ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

  Future<ReceivedList> _newest(ReviewView view) async {
    // In this order, one that completes meanwhile is in both and never in none.
    final arriving = await _api.get(
      '/inspections/arriving',
      (json) => listOf(json, ArrivingInspection.fromJson),
    );
    final page = await _page(view);
    final arrived = {for (final item in page.items) item.id};
    return ReceivedList(
      view: view,
      items: [
        for (final item in page.items)
          if (!_decided.contains(item.id) || item.review != null) item,
      ],
      hasMore: page.hasMore,
      toReview: page.toReview,
      arriving: [
        for (final item in arriving)
          if (!arrived.contains(item.id)) item,
      ],
    );
  }

  Future<ReceivedList> _page(ReviewView view, {String? after}) {
    final query = Uri(queryParameters: {'review': ?view.code, 'after': ?after});
    return _api.get('/inspections?${query.query}', (json) {
      final page = json! as Json;
      return ReceivedList(
        view: view,
        items: listOf(page['items'], ReceivedInspection.fromJson),
        hasMore: page['hasMore']! as bool,
        toReview: page['toReview']! as int,
      );
    });
  }
}

final receivedDetailsProvider = FutureProvider.autoDispose
    .family<InspectionDetails, String>(
      (ref, id) => guardSession(
        ref,
        () => ref
            .read(apiClientProvider)
            .get(
              '/inspections/$id',
              (json) => InspectionDetails.fromJson(json! as Json),
            ),
      ),
      retry: (_, _) => null,
    );

typedef ReceivedFile = ({String inspectionId, String fileId});

final receivedFileProvider = FutureProvider.autoDispose
    .family<Uint8List, ReceivedFile>(
      (ref, file) => guardSession(
        ref,
        () => ref
            .read(apiClientProvider)
            .bytes('/inspections/${file.inspectionId}/files/${file.fileId}'),
      ),
      retry: (_, _) => null,
    );
