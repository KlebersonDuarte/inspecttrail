import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';

import '../app.dart';
import '../session/profile_store.dart';
import 'equipment_screen.dart';
import 'evidence/photo_screen.dart';
import 'evidence/signature_screen.dart';
import 'home_screen.dart';
import 'inspection/inspection_screen.dart';
import 'notifications.dart';
import 'scan/scan_screen.dart';
import 'store/phone_profile_store.dart';
import 'work.dart';

final phoneRoute = GoRoute(
  path: '/',
  builder: (_, _) => const HomeScreen(),
  routes: [
    GoRoute(path: 'scan', builder: (_, _) => const ScanScreen()),
    GoRoute(
      path: 'equipment/:id',
      builder: (_, state) => EquipmentScreen(
        state.pathParameters['id']!,
        key: ValueKey(state.uri),
        assignmentId: state.uri.queryParameters['assignment'],
      ),
    ),
    GoRoute(
      path: 'inspection/:id',
      builder: (_, state) {
        final id = state.pathParameters['id']!;
        return InspectionScreen(id, key: ValueKey(id));
      },
      routes: [
        GoRoute(
          path: 'photo/:item',
          builder: (_, state) => PhotoScreen(
            inspectionId: state.pathParameters['id']!,
            itemId: state.pathParameters['item']!,
          ),
        ),
        GoRoute(
          path: 'signature',
          builder: (_, state) => SignatureScreen(state.pathParameters['id']!),
        ),
      ],
    ),
  ],
);

final List<Override> phoneOverrides = [
  profileStoreProvider.overrideWith(
    (ref) => PhoneProfileStore(ref.watch(phoneDatabaseProvider)),
  ),
  alongsideProvider.overrideWith(
    (ref) => ref.listen(notificationsProvider, (_, _) {}),
  ),
];
