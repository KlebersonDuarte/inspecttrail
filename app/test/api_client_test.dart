import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inspecttrail/src/api_client.dart';
import 'package:inspecttrail/src/session/profile.dart';
import 'package:inspecttrail/src/session/session_problem.dart';
import 'package:inspecttrail/src/session/sign_in_service.dart';

import 'fakes.dart';

void main() {
  ApiClient clientFor(
    Future<http.Response> Function(http.Request request) answer,
  ) => ApiClient(
    baseUrl: Uri.parse('http://api.test'),
    client: MockClient(answer),
    token: () async => 'token-1',
    timeout: const Duration(milliseconds: 50),
  );

  Matcher failsWith(SessionProblem problem) => throwsA(
    isA<SessionException>().having((e) => e.problem, 'problem', problem),
  );

  test('the profile request carries the token', () async {
    late http.Request sent;
    final profile = await clientFor((request) async {
      sent = request;
      return profileOf('supervisor');
    }).profile();

    expect(sent.url.toString(), 'http://api.test/api/v1/me');
    expect(sent.headers['Authorization'], 'Bearer token-1');
    expect(profile.role, Role.supervisor);
  });

  final answers = <String, (http.Response, SessionProblem)>{
    'expired token': (refusal(401, 'invalid_token'), SessionProblem.expired),
    'server failure': (
      http.Response('<html>', 502),
      SessionProblem.unavailable,
    ),
    'refusal that is not JSON': (
      http.Response('<html>', 403),
      SessionProblem.unavailable,
    ),
    'success that is not JSON': (
      http.Response('<html>', 200),
      SessionProblem.unavailable,
    ),
    'unknown role': (profileOf('owner'), SessionProblem.unavailable),
  };
  for (final MapEntry(key: name, value: (answer, problem)) in answers.entries) {
    test('$name becomes ${problem.name}', () {
      expect(clientFor((_) async => answer).profile(), failsWith(problem));
    });
  }

  test('a server that never answers becomes no connection', () {
    final client = clientFor((_) => Completer<http.Response>().future);
    expect(client.profile(), failsWith(SessionProblem.noConnection));
  });

  test('an unknown sign-in failure does not blame the password', () {
    expect(
      FirebaseSignInService.problemFor('internal-error'),
      SessionProblem.unavailable,
    );
    expect(
      FirebaseSignInService.problemFor('invalid-credential'),
      SessionProblem.wrongCredentials,
    );
  });
}
