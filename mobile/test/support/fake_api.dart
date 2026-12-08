import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:josent/api/api_client.dart';
import 'package:josent/api/auth_api.dart';
import 'package:josent/api/token_store.dart';

/// A small in-memory JOSENT API: enough of identity for the sign-in flow.
/// The code is always [code]; tokens rotate on every refresh.
class FakeApi {
  FakeApi({this.code = '123456'});

  final String code;
  final store = MemorySessionStore();
  final requests = <http.Request>[];
  final codesSent = <Map<String, dynamic>>[];
  Map<String, dynamic>? user;
  int _n = 0;
  String? validAccess, validRefresh;

  /// Makes the next calls fail as if the network were down.
  bool offline = false;

  /// Answers the next verify with 429 (locked) instead of checking the code.
  bool lockNextVerify = false;

  late final client = ApiClient(baseUrl: 'http://api.test', store: store, client: MockClient(_handle));
  late final api = AuthApi(client);

  Map<String, dynamic> _tokens() {
    _n++;
    validAccess = 'access-$_n';
    validRefresh = 'refresh-$_n';
    return {'access_token': validAccess, 'refresh_token': validRefresh, 'token_type': 'Bearer'};
  }

  http.Response _json(int status, Object body) =>
      http.Response(jsonEncode(body), status, headers: {'content-type': 'application/json; charset=utf-8'});

  http.Response _problem(int status, String code, {int? retryAfter}) =>
      _json(status, {'status': status, 'code': code, 'detail': code, 'retry_after': ?retryAfter});

  Future<http.Response> _handle(http.Request r) async {
    if (offline) throw http.ClientException('offline');
    requests.add(r);
    final body = r.body.isEmpty ? <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    final authed = r.headers['Authorization'] == 'Bearer $validAccess' && validAccess != null;
    switch ((r.method, r.url.path)) {
      case ('POST', '/v1/auth/otp/request'):
        // Like the server: local Cameroon numbers get +237.
        final raw = (body['phone'] as String).replaceAll(' ', '');
        final phone = RegExp(r'^\d{9}$').hasMatch(raw) ? '+237$raw' : raw;
        if (!RegExp(r'^\+237[62]\d{8}$').hasMatch(phone)) return _problem(400, 'invalid_phone');
        codesSent.add(body);
        return _json(202, {'phone': phone, 'expires_in': 300, 'resend_after': 60});
      case ('POST', '/v1/auth/otp/verify'):
        if (lockNextVerify) {
          lockNextVerify = false;
          return _problem(429, 'rate_limited', retryAfter: 900);
        }
        if (body['code'] != code) return _problem(401, 'invalid_code');
        user ??= {
          'id': 'u1', 'phone': body['phone'], 'name': '', 'language': 'fr', 'city': '', 'intents': <String>[],
          'onboarded_at': null, 'is_platform_admin': false, 'created_at': '2026-12-08T10:00:00Z',
        };
        return _json(200, {'user': user, 'tokens': _tokens()});
      case ('POST', '/v1/auth/refresh'):
        if (body['refresh_token'] != validRefresh) return _problem(401, 'unauthorized');
        return _json(200, {'tokens': _tokens()});
      case ('GET', '/v1/me'):
        return authed ? _json(200, user!) : _problem(401, 'unauthorized');
      case ('PATCH', '/v1/me'):
        if (!authed) return _problem(401, 'unauthorized');
        user = {...user!, ...body, 'onboarded_at': user!['onboarded_at'] ?? '2026-12-08T10:05:00Z'};
        return _json(200, user!);
      case ('POST', '/v1/auth/logout'):
        validAccess = validRefresh = null;
        return http.Response('', 204);
    }
    return _problem(404, 'not_found');
  }

  /// Expires the access token: the next authenticated call must refresh.
  void expireAccess() => validAccess = 'expired';
}
