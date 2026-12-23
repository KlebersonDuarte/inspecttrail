import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../session/session.dart';
import 'catalog.dart';
import 'models.dart';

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
      technician = json['technicianName']! as String,
      failed = json['result'] == 'failed',
      startedAt = _moment(json['startedAt']),
      finishedAt = _moment(json['finishedAt']),
      submittedAt = _moment(json['submittedAt']),
      flags = [
        for (final code in json['flags']! as List<Object?>) Flag.of(code),
      ];

  final String id;
  final String equipmentId;
  final String code;
  final String name;
  final String site;
  final String technician;
  final bool failed;
  final DateTime startedAt;
  final DateTime finishedAt;
  final DateTime submittedAt;
  final List<Flag> flags;

  static DateTime _moment(Object? text) =>
      DateTime.parse(text! as String).toLocal();
}

class ReceivedAnswer {
  ReceivedAnswer(Json? json, Json? item, this.photos)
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
      phoneBlocked = json['phoneBlocked']! as bool;

  static const _patience = Duration(hours: 1);

  final String id;
  final String code;
  final String name;
  final String technician;
  final bool failed;
  final DateTime receivedAt;
  final int missingFiles;
  final bool phoneBlocked;

  bool isLate(DateTime now) => now.difference(receivedAt) > _patience;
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
    return [
      for (final item in items)
        ReceivedAnswer(
          answers.remove(item['id']),
          item,
          photos[item['id']] ?? const [],
        ),
      for (final MapEntry(:key, value: answer) in answers.entries)
        ReceivedAnswer(answer, null, photos[key] ?? const []),
    ];
  }
}

class ReceivedList {
  const ReceivedList({
    required this.items,
    required this.hasMore,
    this.arriving = const [],
    this.unseen = 0,
    this.current = true,
  });

  /// Newest first.
  final List<ReceivedInspection> items;
  final bool hasMore;
  final List<ArrivingInspection> arriving;
  final int unseen;

  /// False when the last update did not work.
  final bool current;

  ReceivedList copyWith({int? unseen, bool? current}) => ReceivedList(
    items: items,
    hasMore: hasMore,
    arriving: arriving,
    unseen: unseen ?? this.unseen,
    current: current ?? this.current,
  );
}

final receivedProvider =
    AsyncNotifierProvider<ReceivedController, ReceivedList>(
      ReceivedController.new,
      retry: (_, _) => null,
    );

/// Follows what the phones send while the panel is open.
class ReceivedController extends AsyncNotifier<ReceivedList> {
  bool _following = false;

  @override
  Future<ReceivedList> build() {
    if (ref.watch(signedInUserProvider) == null) {
      return Future.value(const ReceivedList(items: [], hasMore: false));
    }
    final timer = Timer.periodic(_interval, (_) => unawaited(follow()));
    final lifecycle = AppLifecycleListener(onShow: () => unawaited(follow()));
    ref
      ..onDispose(timer.cancel)
      ..onDispose(lifecycle.dispose);
    return guardSession(ref, _newest);
  }

  /// Puts what is new on top of the pages that are already open.
  Future<void> follow() async {
    if (state.value == null || _following) return;
    final user = ref.read(signedInUserProvider);
    _following = true;
    try {
      final newest = await guardSession(ref, _newest);
      if (!_isCurrent(user)) return;
      final before = state.requireValue;
      final known = {for (final item in before.items) item.id};
      final arrived = newest.items
          .where((item) => !known.contains(item.id))
          .length;
      final continues = arrived < newest.items.length || before.items.isEmpty;
      final unseen = before.unseen + arrived;
      state = AsyncData(
        continues
            ? _merge(
                newest,
                before,
                before.items.isEmpty ? newest : before,
              ).copyWith(unseen: unseen)
            : newest.copyWith(unseen: unseen),
      );
      if (arrived > 0) {
        await ref.read(catalogProvider.notifier).refreshQuietly();
      }
    } on Exception {
      if (_isCurrent(user)) {
        state = AsyncData(state.requireValue.copyWith(current: false));
      }
    } finally {
      _following = false;
    }
  }

  Future<void> loadMore() async {
    final user = ref.read(signedInUserProvider);
    final before = state.requireValue;
    final next = before.items.length ~/ _pageSize + 1;
    final older = await guardSession(ref, () => _page(next));
    if (!_isCurrent(user)) return;
    final latest = state.requireValue;
    state = AsyncData(
      _merge(latest, older, older).copyWith(unseen: latest.unseen),
    );
  }

  /// An answer for someone who already left is not shown to the next person.
  bool _isCurrent(String? user) =>
      ref.mounted && ref.read(signedInUserProvider) == user;

  void markSeen() {
    if (state.value case ReceivedList(unseen: > 0) && final list) {
      state = AsyncData(list.copyWith(unseen: 0));
    }
  }

  static const _pageSize = 50;

  static ReceivedList _merge(
    ReceivedList first,
    ReceivedList second,
    ReceivedList oldest,
  ) {
    final items = {
      for (final item in [...second.items, ...first.items]) item.id: item,
    }.values.toList()..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return ReceivedList(
      items: items,
      hasMore: oldest.hasMore,
      arriving: first.arriving,
    );
  }

  Future<ReceivedList> _newest() async {
    // In this order, one that completes meanwhile is in both and never in none.
    final arriving = await ref
        .read(apiClientProvider)
        .get(
          '/inspections/arriving',
          (json) => listOf(json, ArrivingInspection.fromJson),
        );
    final page = await _page(1);
    final arrived = {for (final item in page.items) item.id};
    return ReceivedList(
      items: page.items,
      hasMore: page.hasMore,
      arriving: [
        for (final item in arriving)
          if (!arrived.contains(item.id)) item,
      ],
    );
  }

  Future<ReceivedList> _page(int number) =>
      ref.read(apiClientProvider).get('/inspections?page=$number', (json) {
        final page = json! as Json;
        return ReceivedList(
          items: listOf(page['items'], ReceivedInspection.fromJson),
          hasMore: page['hasMore']! as bool,
        );
      });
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
