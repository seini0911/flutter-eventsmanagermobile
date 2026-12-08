import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_error.dart';
import 'models.dart';
import 'token_store.dart';

/// The API's address: `--dart-define=API_BASE_URL=…`, else the local stack.
/// The Android emulator reaches the host computer at 10.0.2.2.
String defaultApiUrl() {
  const fromEnv = String.fromEnvironment('API_BASE_URL');
  if (fromEnv.isNotEmpty) return fromEnv;
  final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  return android ? 'http://10.0.2.2:18080' : 'http://localhost:18080';
}

/// JSON over HTTP to the JOSENT API. Authenticated calls refresh an expired
/// access token once (rotation: the refresh token changes every time) and
/// report [onSessionExpired] when the session is over.
class ApiClient {
  ApiClient({required this.baseUrl, required this.store, http.Client? client, this.timeout = const Duration(seconds: 20)})
      : _http = client ?? http.Client();

  final String baseUrl;
  final SessionStore store;
  final http.Client _http;
  final Duration timeout;

  /// Called when the refresh token is refused: the user must sign in again.
  void Function()? onSessionExpired;

  Future<Tokens?>? _refreshing;

  Future<Map<String, dynamic>?> call(String method, String path, {Object? body, bool auth = false}) async {
    final json = await callJson(method, path, body: body, auth: auth);
    return json is Map<String, dynamic> ? json : null;
  }

  /// A JSON list, e.g. `GET /v1/events`.
  Future<List<Map<String, dynamic>>> list(String path, {bool auth = true}) async {
    final json = await callJson('GET', path, auth: auth);
    return [for (final e in (json as List?) ?? const []) e as Map<String, dynamic>];
  }

  /// Any JSON answer (object, list or nothing).
  Future<Object?> callJson(String method, String path, {Object? body, bool auth = false}) async {
    if (!auth) return _send(method, path, body: body);
    final tokens = await store.readTokens();
    if (tokens == null) throw const ApiException(status: 401, code: 'unauthorized');
    try {
      return await _send(method, path, body: body, token: tokens.access);
    } on ApiException catch (e) {
      if (!e.isUnauthorized) rethrow;
      final fresh = await _refresh(tokens);
      if (fresh == null) rethrow;
      return _send(method, path, body: body, token: fresh.access);
    }
  }

  /// One refresh at a time: concurrent calls wait for the same new tokens.
  Future<Tokens?> _refresh(Tokens stale) {
    return _refreshing ??= () async {
      try {
        final current = await store.readTokens();
        if (current != null && current.refresh != stale.refresh) return current; // already rotated
        final res = await _send('POST', '/v1/auth/refresh', body: {'refresh_token': stale.refresh}) as Map<String, dynamic>;
        final t = Tokens.fromJson(res['tokens'] as Map<String, dynamic>);
        await store.writeTokens(t);
        return t;
      } on ApiException catch (e) {
        if (e.isNetwork) rethrow;
        await store.clear();
        onSessionExpired?.call();
        return null;
      } finally {
        _refreshing = null;
      }
    }();
  }

  Future<Object?> _send(String method, String path, {Object? body, String? token}) async {
    final req = http.Request(method, Uri.parse('$baseUrl$path'));
    req.headers['Accept'] = 'application/json';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await http.Response.fromStream(await _http.send(req).timeout(timeout));
    } on Object {
      throw const ApiException.network();
    }
    final Object? json = res.body.isEmpty ? null : _decode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return json;
    }
    final j = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    throw ApiException(
      status: res.statusCode,
      code: (j['code'] as String?) ?? 'http_${res.statusCode}',
      message: (j['detail'] as String?) ?? '',
      retryAfter: (j['retry_after'] as num?)?.toInt() ?? int.tryParse(res.headers['retry-after'] ?? ''),
    );
  }

  static Object? _decode(String s) {
    try {
      return jsonDecode(s);
    } on FormatException {
      return null;
    }
  }
}
