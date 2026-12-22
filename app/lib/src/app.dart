import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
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
      GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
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

class InspectTrailApp extends ConsumerWidget {
  const InspectTrailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'InspectTrail',
    debugShowCheckedModeBanner: false,
    theme: _theme(Brightness.light),
    darkTheme: _theme(Brightness.dark),
    routerConfig: ref.watch(routerProvider),
  );

  static ThemeData _theme(Brightness brightness) => ThemeData(
    fontFamily: 'Roboto',
    splashFactory: InkRipple.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0B5D5B),
      brightness: brightness,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
    ),
  );
}
