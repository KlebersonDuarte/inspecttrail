import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../api_client.dart';
import '../json.dart';
import '../session/session.dart';
import '../session/session_problem.dart';
import '../today.dart';
import 'store/inspection_store.dart';
import 'store/phone_data.dart';
import 'store/phone_database.dart';

final phoneDatabaseProvider = Provider<PhoneDatabase>((ref) {
  final database = PhoneDatabase();
  ref.onDispose(database.close);
  return database;
});

final downloadStoreProvider = Provider<DownloadStore>(
  (ref) => DownloadStore(ref.watch(phoneDatabaseProvider)),
);

final inspectionStoreProvider = Provider<InspectionStore>(
  (ref) => InspectionStore(ref.watch(phoneDatabaseProvider)),
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final workProvider = StreamProvider<Work>(
  (ref) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(inspectionStoreProvider).watchWork(user),
  },
  retry: (_, _) => null,
);

final equipmentProvider = StreamProvider.autoDispose.family<WorkItem?, String>(
  (ref, id) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(inspectionStoreProvider).watchEquipment(id, user),
  },
  retry: (_, _) => null,
);

final inspectionProvider = StreamProvider.autoDispose.family<WorkItem?, String>(
  (ref, id) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(inspectionStoreProvider).watchInspection(id, user),
  },
  retry: (_, _) => null,
);

final lastDownloadProvider = StreamProvider<DateTime?>(
  (ref) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(downloadStoreProvider).watchLast(user),
  },
  retry: (_, _) => null,
);

class DownloadStatus {
  const DownloadStatus({this.running = false, this.problem});

  final bool running;
  final SessionProblem? problem;
}

final downloadProvider = NotifierProvider<DownloadController, DownloadStatus>(
  DownloadController.new,
);

/// Updates the phone when the person enters, comes back or asks for it.
class DownloadController extends Notifier<DownloadStatus> {
  Future<SessionProblem?>? _current;

  @override
  DownloadStatus build() {
    if (ref.watch(signedInUserProvider) == null) return const DownloadStatus();
    final lifecycle = AppLifecycleListener(
      onResume: () {
        ref.invalidate(todayProvider);
        unawaited(run());
      },
    );
    ref.onDispose(lifecycle.dispose);
    unawaited(Future.microtask(run));
    return const DownloadStatus(running: true);
  }

  Future<SessionProblem?> run() =>
      _current ??= _download().whenComplete(() => _current = null);

  Future<SessionProblem?> _download() async {
    if (!ref.mounted) return null;
    state = DownloadStatus(running: true, problem: state.problem);
    final store = ref.read(downloadStoreProvider);
    final now = ref.read(clockProvider);
    SessionProblem? problem;
    try {
      final data = await guardSession(
        ref,
        () => ref
            .read(apiClientProvider)
            .get('/sync', (json) => PhoneData.fromJson(json! as Json)),
      );
      await store.apply(data, now());
    } on SessionException catch (error) {
      problem = error.problem;
    }
    if (ref.mounted) state = DownloadStatus(problem: problem);
    return problem;
  }
}
