import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';

import '../session/profile_store.dart';
import 'equipment_screen.dart';
import 'home_screen.dart';
import 'inspection/inspection_screen.dart';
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
      builder: (_, state) => EquipmentScreen(state.pathParameters['id']!),
    ),
    GoRoute(
      path: 'inspection/:id',
      builder: (_, state) => InspectionScreen(state.pathParameters['id']!),
    ),
  ],
);

final List<Override> phoneOverrides = [
  profileStoreProvider.overrideWith(
    (ref) => PhoneProfileStore(ref.watch(phoneDatabaseProvider)),
  ),
];
