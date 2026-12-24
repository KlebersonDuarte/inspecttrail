import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/panel/panel_routes.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_catalog.dart';
import 'fakes.dart';

Future<FakeCatalog> openPanel(
  WidgetTester tester, {
  FakeCatalog? catalog,
  Size size = const Size(1360, 900),
  DateTime Function()? clock,
  FutureOr<http.Response> Function(http.Request request)? answer,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = catalog ?? FakeCatalog();
  await openApp(
    tester,
    signIn: FakeSignInService(signedIn: true),
    server: answer ?? server.answer,
    kind: AppKind.panel,
    home: panelRoute,
    clock: clock,
  );
  return server;
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

/// Holds the answers that match, until the test lets them go.
class Gate {
  Gate(this.server, this.matches);

  final FakeCatalog server;
  final bool Function(http.Request request) matches;
  final _held = <Completer<void>>[];

  int get held => _held.length;

  Future<http.Response> answer(http.Request request) async {
    if (matches(request)) {
      final hold = Completer<void>();
      _held.add(hold);
      await hold.future;
    }
    return server.answer(request);
  }

  void release() => _held.removeAt(0).complete();

  void fail() => _held.removeAt(0).completeError(http.ClientException('lost'));
}
