import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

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
    baseUrl: Environment.server,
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

  /// For a request that also reads or sends the photos.
  static const waitForFile = Duration(minutes: 1);

  final Uri baseUrl;
  final http.Client client;
  final Future<String> Function({bool refresh}) token;
  final Duration timeout;

  Future<Profile> profile() =>
      get('/me', (json) => Profile.fromJson(json! as Map<String, Object?>));

  Future<T> get<T>(String path, T Function(Object? json) parse) =>
      _send('GET', path, null, parse);

  Future<T> post<T>(
    String path,
    Object? body,
    T Function(Object? json) parse, {
    Duration? timeout,
  }) async =>
      _parsed(await _request('POST', path, body, timeout: timeout), parse);

  Future<T> put<T>(String path, Object body, T Function(Object? json) parse) =>
      _send('PUT', path, body, parse);

  Future<T> patch<T>(
    String path,
    Object body,
    T Function(Object? json) parse,
  ) => _send('PATCH', path, body, parse);

  Future<T> putBytes<T>(
    String path,
    Uint8List bytes,
    T Function(Object? json) parse, {
    Map<String, String> headers = const {},
    Duration? timeout,
  }) async => _parsed(
    await _request('PUT', path, bytes, headers: headers, timeout: timeout),
    parse,
  );

  /// Returns nothing when the server still has the known version.
  Future<(T, String?)?> getChanged<T>(
    String path,
    String? knownVersion,
    T Function(Object? json) parse,
  ) async {
    final response = await _request(
      'GET',
      path,
      null,
      headers: {'If-None-Match': ?knownVersion},
    );
    return response.statusCode == 304
        ? null
        : (_parsed(response, parse), response.headers['etag']);
  }

  Future<String> text(String path) async =>
      utf8.decode((await _request('GET', path, null)).bodyBytes);

  Future<Uint8List> bytes(String path) async =>
      (await _request('GET', path, null, timeout: waitForFile)).bodyBytes;

  Future<T> _send<T>(
    String method,
    String path,
    Object? body,
    T Function(Object? json) parse,
  ) async => _parsed(await _request(method, path, body), parse);

  static T _parsed<T>(http.Response response, T Function(Object? json) parse) {
    try {
      return parse(jsonDecode(utf8.decode(response.bodyBytes)));
    } on Object {
      throw const SessionException(SessionProblem.unavailable);
    }
  }

  Future<http.Response> _request(
    String method,
    String path,
    Object? body, {
    Map<String, String> headers = const {},
    Duration? timeout,
  }) async {
    Future<http.Response> attempt({required bool refresh}) async => _answer(
      method,
      path,
      body,
      headers: headers,
      timeout: timeout ?? this.timeout,
      token: await token(refresh: refresh),
    );

    var response = await attempt(refresh: false);
    if (response.statusCode == 401 &&
        _problemFor(response) == SessionProblem.expired) {
      response = await attempt(refresh: true);
    }
    if (response.statusCode case 200 || 201) return response;
    if (response.statusCode == 304 && headers.containsKey('If-None-Match')) {
      return response;
    }
    if (response.statusCode case 404 || 409 || 413 || 422) {
      if (_refusal(response) case final refusal?) throw refusal;
    }
    throw SessionException(_problemFor(response));
  }

  Future<http.Response> _answer(
    String method,
    String path,
    Object? body, {
    required Map<String, String> headers,
    required Duration timeout,
    required String token,
  }) async {
    final request = http.Request(method, baseUrl.resolve('/api/v1$path'))
      ..headers.addAll(headers)
      ..headers['Authorization'] = 'Bearer $token';
    switch (body) {
      case null:
        break;
      case final Uint8List bytes:
        request
          ..headers['Content-Type'] = 'application/octet-stream'
          ..bodyBytes = bytes;
      case _:
        request
          ..headers['Content-Type'] = 'application/json; charset=utf-8'
          ..body = jsonEncode(body);
    }
    try {
      return await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on Exception {
      throw const SessionException(SessionProblem.noConnection);
    }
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

  /// An answer without a code did not come from this service, but from a hotel
  /// network or a proxy on the way.
  static SessionProblem _problemFor(http.Response response) =>
      switch ((response.statusCode, _code(response))) {
        (401, String()) => SessionProblem.expired,
        (403, 'user_not_registered') => SessionProblem.notRegistered,
        (403, 'user_inactive') => SessionProblem.inactive,
        (403, 'role_not_allowed') => SessionProblem.wrongRole,
        (403, 'device_revoked') => SessionProblem.phoneBlocked,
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
