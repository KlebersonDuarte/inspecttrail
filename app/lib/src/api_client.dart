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

  Future<Profile> profile() =>
      get('/me', (json) => Profile.fromJson(json! as Map<String, Object?>));

  Future<T> get<T>(String path, T Function(Object? json) parse) =>
      _send('GET', path, null, parse);

  Future<T> post<T>(String path, Object body, T Function(Object? json) parse) =>
      _send('POST', path, body, parse);

  Future<T> put<T>(String path, Object body, T Function(Object? json) parse) =>
      _send('PUT', path, body, parse);

  Future<T> patch<T>(
    String path,
    Object body,
    T Function(Object? json) parse,
  ) => _send('PATCH', path, body, parse);

  Future<String> text(String path) async =>
      utf8.decode((await _request('GET', path, null)).bodyBytes);

  Future<T> _send<T>(
    String method,
    String path,
    Object? body,
    T Function(Object? json) parse,
  ) async {
    final response = await _request(method, path, body);
    try {
      return parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } on Object {
      throw const SessionException(SessionProblem.unavailable);
    }
  }

  Future<http.Response> _request(
    String method,
    String path,
    Object? body,
  ) async {
    final request = http.Request(method, baseUrl.resolve('/api/v1$path'))
      ..headers['Authorization'] = 'Bearer ${await token()}';
    if (body != null) {
      request
        ..headers['Content-Type'] = 'application/json; charset=utf-8'
        ..body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on Exception {
      throw const SessionException(SessionProblem.noConnection);
    }
    if (response.statusCode case 200 || 201) return response;
    if (response.statusCode case 404 || 409 || 422) {
      if (_refusal(response) case final refusal?) throw refusal;
    }
    throw SessionException(_problemFor(response));
  }

  static RefusedException? _refusal(http.Response response) {
    try {
      final problem = jsonDecode(utf8.decode(response.bodyBytes));
      if (problem case {
        'code': final String code,
        'detail': final String text,
      }) {
        final errors = switch (problem) {
          {'errors': final Map<String, Object?> errors} => errors.values,
          _ => const <Object?>[],
        };
        final details = [
          for (final error in errors)
            if (error case [final String message, ...]) message,
        ];
        return RefusedException(
          code,
          details.isEmpty ? text : details.toSet().join(' '),
        );
      }
    } on FormatException {
      return null;
    }
    return null;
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

class RefusedException implements Exception {
  const RefusedException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'RefusedException($code)';
}
