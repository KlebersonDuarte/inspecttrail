import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inspecttrail/src/api_client.dart';
import 'package:inspecttrail/src/app.dart';
import 'package:inspecttrail/src/app_kind.dart';
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:inspecttrail/src/session/sign_in_service.dart';
import 'package:inspecttrail/src/today.dart';

import 'fake_catalog.dart';

const password = 'correct-password';

class FakeSignInService implements SignInService {
  FakeSignInService({this.signedIn = false});

  bool signedIn;
  int attempts = 0;
  String? lastEmail;
  SessionProblem? failure;
  Completer<void>? hold;
  int refreshes = 0;

  @override
  Future<bool> hasAccount() async => signedIn;

  @override
  Future<void> signIn(String email, String typedPassword) async {
    attempts++;
    lastEmail = email;
    await hold?.future;
    if (failure case final problem?) throw SessionException(problem);
    if (typedPassword != password) {
      throw const SessionException(SessionProblem.wrongCredentials);
    }
    signedIn = true;
  }

  @override
  Future<String> token({bool refresh = false}) async {
    if (refresh) refreshes++;
    return refreshes == 0 ? 'token' : 'token-$refreshes';
  }

  @override
  Future<void> signOut() async => signedIn = false;
}

http.Response profileOf(String role, {String name = 'Ana Demo'}) =>
    http.Response(
      jsonEncode({'id': 't1', 'displayName': name, 'role': role}),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

http.Response refusal(int status, String code) => http.Response(
  jsonEncode({'code': code, 'detail': 'Refused: $code.'}),
  status,
);

final _emptyHome = GoRoute(path: '/', builder: (_, _) => const SizedBox());

Future<void> openApp(
  WidgetTester tester, {
  required FakeSignInService signIn,
  FutureOr<http.Response> Function()? api,
  FutureOr<http.Response> Function(http.Request request)? server,
  AppKind kind = AppKind.technician,
  RouteBase? home,
  DateTime Function()? clock,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appKindProvider.overrideWithValue(kind),
        homeRouteProvider.overrideWithValue(home ?? _emptyHome),
        clockProvider.overrideWithValue(clock ?? () => today),
        signInServiceProvider.overrideWithValue(signIn),
        apiClientProvider.overrideWithValue(
          ApiClient(
            baseUrl: Uri.parse('http://api.test'),
            client: MockClient(
              (request) async => switch (request.url.path) {
                '/api/v1/me' when api != null => api(),
                _ => (server ?? FakeCatalog().answer)(request),
              },
            ),
            token: signIn.token,
          ),
        ),
        ...overrides,
      ],
      child: const InspectTrailApp(),
    ),
  );
  await tester.pumpAndSettle();
}
