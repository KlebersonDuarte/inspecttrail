import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'app_kind.dart';
import 'design/broken_view.dart';
import 'environment.dart';
import 'session/open_sign_in.dart';
import 'session/sign_in_service.dart';

Future<void> start(
  AppKind kind,
  RouteBase home, {
  List<Override> overrides = const [],
}) async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_fontLicense);
  if (kReleaseMode) BrokenView.install();
  Environment.check();

  final signIn = await openSignIn(kind);

  runApp(
    ProviderScope(
      overrides: [
        appKindProvider.overrideWithValue(kind),
        homeRouteProvider.overrideWithValue(home),
        signInServiceProvider.overrideWithValue(signIn),
        ...overrides,
      ],
      child: const InspectTrailApp(),
    ),
  );
}

Stream<LicenseEntry> _fontLicense() async* {
  final text = await rootBundle.loadString('assets/fonts/LICENSE.txt');
  yield LicenseEntryWithLineBreaks(['Archivo'], text);
}
