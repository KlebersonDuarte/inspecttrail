import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
    token: ({refresh = false}) async => refresh ? 'token-2' : 'token-1',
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
    'hotel page instead of the service': (
      http.Response('<html>Sign in to the hotel</html>', 401),
      SessionProblem.unavailable,
    ),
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

  test('an old token is renewed once', () async {
    final tokens = <String?>[];
    final profile = await clientFor((request) async {
      tokens.add(request.headers['Authorization']);
      return tokens.length == 1
          ? refusal(401, 'invalid_token')
          : profileOf('technician');
    }).profile();

    expect(tokens, ['Bearer token-1', 'Bearer token-2']);
    expect(profile.role, Role.technician);
  });

  test('bytes are sent exactly as they are', () async {
    final bytes = utf8.encode('{"note":"Pressão  baixa"}');
    late http.Request sent;
    await clientFor((request) async {
      sent = request;
      return http.Response('{}', 200);
    }).putBytes('/inspections/1', bytes, (_) {});

    expect(sent.bodyBytes, bytes);
    expect(sent.headers['Content-Type'], 'application/octet-stream');
  });

  test('an unchanged answer has no content', () async {
    final client = clientFor(
      (request) async => request.headers['If-None-Match'] == '"v1"'
          ? http.Response('', 304)
          : http.Response('[1]', 200, headers: {'etag': '"v1"'}),
    );

    expect(await client.getChanged('/sync', null, (json) => '$json'), (
      '[1]',
      '"v1"',
    ));
    expect(await client.getChanged('/sync', '"v1"', (json) => json), isNull);
  });

  test('a document that is too large is a final refusal', () {
    final client = clientFor((_) async => refusal(413, 'document_too_large'));
    expect(
      client.putBytes('/inspections/1', Uint8List(1), (_) {}),
      throwsA(isA<RefusedException>()),
    );
  });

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
