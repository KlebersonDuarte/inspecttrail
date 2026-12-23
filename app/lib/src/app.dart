import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'design/theme.dart';
import 'session/opening_screen.dart';
import 'session/session.dart';
import 'session/sign_in_screen.dart';

/// Each application brings its own screens, so neither carries the other.
final homeRouteProvider = Provider<RouteBase>(
  (ref) => throw UnimplementedError('Provided when the app starts.'),
);

/// What an application keeps running next to its screens.
final alongsideProvider = Provider<void>((ref) {});

final messengerKeyProvider = Provider(
  (ref) => GlobalKey<ScaffoldMessengerState>(),
);

final routerProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, current) => session.value = current);

  final router = GoRouter(
    refreshListenable: session,
    redirect: (context, state) {
      final location = state.matchedLocation;
      return switch (session.value) {
        SessionOpening() || SessionUnreachable() =>
          location == '/opening'
              ? null
              : Uri(
                  path: '/opening',
                  queryParameters: {'from': '${state.uri}'},
                ).toString(),
        SignedOut() => '/sign-in',
        SignedIn() when location == '/opening' => _asked(state.uri),
        SignedIn() when location == '/sign-in' => '/',
        SignedIn() => null,
      };
    },
    onException: (_, _, router) => router.go('/'),
    routes: [
      ref.read(homeRouteProvider),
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

/// Where the person was before the page was reloaded.
String _asked(Uri opening) => switch (opening.queryParameters['from']) {
  final from? when from.startsWith('/') && !from.startsWith('//') => from,
  _ => '/',
};

class InspectTrailApp extends ConsumerWidget {
  const InspectTrailApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(alongsideProvider);
    return MaterialApp.router(
      title: 'InspectTrail',
      debugShowCheckedModeBanner: false,
      theme: inspectTrailTheme(Brightness.light),
      darkTheme: inspectTrailTheme(Brightness.dark),
      scaffoldMessengerKey: ref.watch(messengerKeyProvider),
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) => Theme(
        data: withNoticeWidth(
          Theme.of(context),
          MediaQuery.sizeOf(context).width,
        ),
        child: AnnotatedRegion(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
      ),
    );
  }
}
