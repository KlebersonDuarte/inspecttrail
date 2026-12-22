import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'environment.dart';
import 'session/profile.dart';
import 'session/session_problem.dart';
import 'session/sign_in_service.dart';

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(
    baseUrl: Uri.parse(Environment.apiUrl),
    client: ref.watch(httpClientProvider),
    token: ref.watch(signInServiceProvider).token,
  ),
);

class ApiClient {
  const ApiClient({
    required this.baseUrl,
    required this.client,
    required this.token,
    this.timeout = const Duration(seconds: 15),
  });

  final Uri baseUrl;
  final http.Client client;
  final Future<String> Function() token;
  final Duration timeout;

  Future<Profile> profile() async {
    final body = await _get('/api/v1/me');
    try {
      return Profile.fromJson(jsonDecode(body) as Map<String, Object?>);
    } on Object {
      throw const SessionException(SessionProblem.unavailable);
    }
  }

  Future<String> _get(String path) async {
    final headers = {'Authorization': 'Bearer ${await token()}'};
    final http.Response response;
    try {
      response = await client
          .get(baseUrl.resolve(path), headers: headers)
          .timeout(timeout);
    } on Exception {
      throw const SessionException(SessionProblem.noConnection);
    }
    if (response.statusCode == 200) return utf8.decode(response.bodyBytes);
    throw SessionException(_problemFor(response));
  }

  static SessionProblem _problemFor(http.Response response) =>
      switch ((response.statusCode, _code(response))) {
        (401, _) => SessionProblem.expired,
        (403, 'user_not_registered') => SessionProblem.notRegistered,
        (403, 'user_inactive') => SessionProblem.inactive,
        (403, 'role_not_allowed') => SessionProblem.wrongRole,
        _ => SessionProblem.unavailable,
      };

  static Object? _code(http.Response response) {
    try {
      return switch (jsonDecode(response.body)) {
        {'code': final Object? code} => code,
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }
}
