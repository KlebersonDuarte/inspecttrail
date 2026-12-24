import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../json.dart';
import '../session/session.dart';

const _interval = Duration(seconds: 30);
const _closeInterval = Duration(seconds: 2);
const _closeLooks = 6;

enum TicketState {
  waiting,
  opened,
  attention;

  static TicketState of(Object? code) =>
      values.firstWhere((state) => state.name == code, orElse: () => waiting);
}

/// The ticket that a critical failure opens in SupportFlow.
class FailureTicket {
  FailureTicket.fromJson(Json json)
    : id = json['id']! as String,
      inspectionId = json['inspectionId']! as String,
      itemId = json['itemId']! as String,
      prompt = json['prompt']! as String,
      code = json['equipmentCode']! as String,
      name = json['equipmentName']! as String,
      site = json['siteName']! as String,
      createdAt = DateTime.parse(json['createdAt']! as String).toLocal(),
      state = TicketState.of(json['state']),
      problem = json['problem'] as String?,
      nextAttemptAt = switch (json['nextAttemptAt']) {
        final String moment => DateTime.parse(moment).toLocal(),
        _ => null,
      },
      protocol = json['protocol'] as String?,
      remoteStatus = json['remoteStatus'] as String?;

  static const gone = 'NotFound';

  final String id;
  final String inspectionId;
  final String itemId;
  final String prompt;
  final String code;
  final String name;
  final String site;
  final DateTime createdAt;
  final TicketState state;
  final String? problem;
  final DateTime? nextAttemptAt;
  final String? protocol;

  /// How SupportFlow describes it, the last time that this server looked.
  final String? remoteStatus;

  bool get isGone => remoteStatus == gone;

  bool hasNewsAfter(FailureTicket before) =>
      state != before.state ||
      problem != before.problem ||
      nextAttemptAt != before.nextAttemptAt;
}

class TicketList {
  const TicketList({
    required this.connected,
    required this.items,
    this.notOpened = 0,
    this.hasMore = false,
    this.trying = const {},
  });

  /// False when this server does not know any SupportFlow.
  final bool connected;

  /// The ones that need someone, the ones that wait and then the open ones.
  final List<FailureTicket> items;

  /// Asked for again now, still without an answer.
  final Set<String> trying;

  /// Also counts the ones that did not fit in [items].
  final int notOpened;
  final bool hasMore;

  FailureTicket? find(String id) =>
      items.where((ticket) => ticket.id == id).firstOrNull;

  TicketList copyWith({List<FailureTicket>? items, Set<String>? trying}) =>
      TicketList(
        connected: connected,
        items: items ?? this.items,
        notOpened: notOpened,
        hasMore: hasMore,
        trying: trying ?? this.trying,
      );
}

final ticketsProvider = AsyncNotifierProvider<TicketsController, TicketList>(
  TicketsController.new,
  retry: (_, _) => null,
);

class TicketsController extends AsyncNotifier<TicketList> {
  final _looks = <String, Timer>{};

  @override
  Future<TicketList> build() {
    if (ref.watch(signedInUserProvider) == null) {
      return Future.value(const TicketList(connected: true, items: []));
    }
    final timer = Timer.periodic(_interval, (_) => unawaited(follow()));
    final lifecycle = AppLifecycleListener(onShow: () => unawaited(follow()));
    ref
      ..onDispose(timer.cancel)
      ..onDispose(lifecycle.dispose)
      ..onDispose(() {
        for (final look in _looks.values) {
          look.cancel();
        }
        _looks.clear();
      });
    return _load();
  }

  /// A failed update keeps what is shown, and the next one corrects it.
  Future<void> follow() async {
    final user = ref.read(signedInUserProvider);
    try {
      final latest = await _load();
      if (!ref.mounted || ref.read(signedInUserProvider) != user) return;
      state = AsyncData(
        latest.copyWith(trying: state.value?.trying ?? const {}),
      );
    } on Exception catch (error) {
      debugPrint('The tickets were not updated: ${error.runtimeType}');
    }
  }

  Future<void> tryAgain(String id) async {
    final asked = await guardSession(
      ref,
      () => ref
          .read(apiClientProvider)
          .post(
            '/tickets/$id/retry',
            null,
            (json) => FailureTicket.fromJson(json! as Json),
          ),
    );
    if (!ref.mounted) return;
    final list = state.value;
    if (list == null || list.find(id) == null) return follow();
    state = AsyncData(
      list.copyWith(
        items: [for (final other in list.items) other.id == id ? asked : other],
        trying: {...list.trying, id},
      ),
    );
    _lookClosely(asked);
  }

  /// The server tries in the background, so its answer comes a little later.
  void _lookClosely(FailureTicket asked) {
    var left = _closeLooks;
    _looks[asked.id]?.cancel();
    _looks[asked.id] = Timer.periodic(_closeInterval, (timer) async {
      left--;
      await follow();
      if (!ref.mounted || !timer.isActive) return;
      final now = state.value?.find(asked.id);
      if (left > 0 && now != null && !now.hasNewsAfter(asked)) return;
      timer.cancel();
      _looks.remove(asked.id);
      final list = state.requireValue;
      state = AsyncData(
        list.copyWith(trying: {...list.trying}..remove(asked.id)),
      );
    });
  }

  Future<TicketList> _load() => guardSession(
    ref,
    () => ref.read(apiClientProvider).get('/tickets', (json) {
      final list = json! as Json;
      final items = listOf(list['items'], FailureTicket.fromJson);
      return TicketList(
        connected: list['connected']! as bool,
        notOpened: list['unopened']! as int,
        hasMore: list['hasMore']! as bool,
        items: [
          for (final state in const [
            TicketState.attention,
            TicketState.waiting,
            TicketState.opened,
          ])
            ...items.where((ticket) => ticket.state == state),
        ],
      );
    }),
  );
}
