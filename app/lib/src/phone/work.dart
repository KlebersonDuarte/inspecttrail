import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../session/session.dart';
import 'evidence/device_key.dart';
import 'store/delivery_store.dart';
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
  (ref) => InspectionStore(
    ref.watch(phoneDatabaseProvider),
    ref.watch(deviceKeyProvider),
  ),
);

final deliveryStoreProvider = Provider<DeliveryStore>(
  (ref) => DeliveryStore(ref.watch(phoneDatabaseProvider)),
);

final workProvider = StreamProvider<Work>(
  (ref) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(inspectionStoreProvider).watchWork(user),
  },
  retry: (_, _) => null,
);

final equipmentProvider = StreamProvider.autoDispose
    .family<WorkItem?, ({String id, String? assignmentId})>(
      (ref, shown) => switch (ref.watch(signedInUserProvider)) {
        null => const Stream.empty(),
        final user =>
          ref
              .watch(inspectionStoreProvider)
              .watchEquipment(shown.id, user, assignmentId: shown.assignmentId),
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

/// Missing after the photo was delivered to the server.
final evidenceProvider = FutureProvider.autoDispose.family<Uint8List?, String>(
  (ref, fileId) => ref.watch(inspectionStoreProvider).contentOf(fileId),
  retry: (_, _) => null,
);

/// Where the technician does this work.
String locationOf(WorkItem work) => switch (work.inspection) {
  final inspection? => '/inspection/${inspection.id}',
  null => '/equipment/${work.equipment.id}?assignment=${work.assignment!.id}',
};

final lastDownloadProvider = StreamProvider<DateTime?>(
  (ref) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(downloadStoreProvider).watchLast(user),
  },
  retry: (_, _) => null,
);

final sentProvider = StreamProvider<List<SentInspection>>(
  (ref) => switch (ref.watch(signedInUserProvider)) {
    null => const Stream.empty(),
    final user => ref.watch(deliveryStoreProvider).watchSent(user),
  },
  retry: (_, _) => null,
);
