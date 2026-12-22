import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app_kind.dart';
import 'design/theme.dart';
import 'panel/board_screen.dart';
import 'panel/checklists_screen.dart';
import 'panel/equipment_screen.dart';
import 'panel/panel_shell.dart';
import 'phone/home_screen.dart';
import 'session/opening_screen.dart';
import 'session/session.dart';
import 'session/sign_in_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, current) => session.value = current);

  final router = GoRouter(
    refreshListenable: session,
    redirect: (context, state) {
      final location = state.matchedLocation;
      return switch (session.value) {
        SessionOpening() || SessionUnreachable() => '/opening',
        SignedOut() => '/sign-in',
        SignedIn() when location == '/opening' || location == '/sign-in' => '/',
        SignedIn() => null,
      };
    },
    routes: [
      switch (ref.read(appKindProvider)) {
        AppKind.technician => GoRoute(
          path: '/',
          builder: (_, _) => const HomeScreen(),
        ),
        AppKind.panel => _panel,
      },
      GoRoute(path: '/opening', builder: (_, _) => const OpeningScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});

final _panel = StatefulShellRoute.indexedStack(
  builder: (_, _, navigation) => PanelShell(navigation: navigation),
  branches: [
    for (final (path, screen) in const [
      ('/', BoardScreen()),
      ('/equipment', EquipmentScreen()),
      ('/checklists', ChecklistsScreen()),
    ])
      StatefulShellBranch(
        routes: [GoRoute(path: path, builder: (_, _) => screen)],
      ),
  ],
);

class InspectTrailApp extends ConsumerWidget {
  const InspectTrailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'InspectTrail',
    debugShowCheckedModeBanner: false,
    theme: inspectTrailTheme(Brightness.light),
    darkTheme: inspectTrailTheme(Brightness.dark),
    routerConfig: ref.watch(routerProvider),
  );
}
