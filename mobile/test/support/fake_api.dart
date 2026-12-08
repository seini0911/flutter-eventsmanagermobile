import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:josent/api/api_client.dart';
import 'package:josent/api/auth_api.dart';
import 'package:josent/api/models.dart';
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

  /// Events and their guests, as the server would keep them.
  final events = <Map<String, dynamic>>[];
  final guests = <String, List<Map<String, dynamic>>>{};

  /// Starts signed in as an onboarded user, as after a previous launch.
  Future<void> signIn({String name = 'Brenda Ngo'}) async {
    user = {
      'id': 'u1', 'phone': '+237690000001', 'name': name, 'language': 'fr', 'city': 'Douala', 'intents': ['organise'],
      'onboarded_at': '2026-12-08T10:05:00Z', 'is_platform_admin': false, 'created_at': '2026-12-08T10:00:00Z',
    };
    final t = _tokens();
    await store.writeTokens(Tokens(access: t['access_token'] as String, refresh: t['refresh_token'] as String));
    await store.writeUser(User.fromJson(user!));
  }

  Map<String, dynamic> _withStats(Map<String, dynamic> e) {
    final gs = guests[e['id']] ?? const [];
    int count(String s) => gs.where((g) => g['rsvp_status'] == s).length;
    return {
      ...e,
      'stats': {
        'guests': gs.length,
        'places': gs.fold<int>(0, (n, g) => n + (g['places'] as int)),
        'attending': count('attending'),
        'attending_places': gs.where((g) => g['rsvp_status'] == 'attending').fold<int>(0, (n, g) => n + (g['rsvp_places'] as int)),
        'declined': count('declined'),
        'pending': count('pending'),
        'checked_in': 0,
      },
    };
  }

  /// A guest's reply, as if they answered on their invitation page.
  void reply(String eventId, String name, {required String status, int places = 1}) {
    final g = guests[eventId]!.firstWhere((g) => g['name'] == name);
    g['rsvp_status'] = status;
    g['rsvp_places'] = status == 'attending' ? places : 0;
  }

  http.Response? _events(String method, List<String> seg, Map<String, dynamic> body) {
    Map<String, dynamic>? find(String id) => events.where((e) => e['id'] == id).firstOrNull;
    switch ((method, seg)) {
      case ('GET', []):
        return _json(200, [for (final e in events) _withStats(e)]);
      case ('POST', []):
        if ((body['title'] as String? ?? '').trim().isEmpty) return _problem(400, 'invalid_request');
        final parts = [...(body['parts'] as List).cast<Map<String, dynamic>>()]
          ..sort((a, b) => (a['starts_at'] as String).compareTo(b['starts_at'] as String));
        final e = {
          'id': 'e${events.length + 1}', 'type': body['type'], 'title': (body['title'] as String).trim(), 'message': body['message'] ?? '',
          'parts': parts, 'starts_at': parts.first['starts_at'], 'status': 'active', 'created_at': '2026-12-08T10:00:00Z',
        };
        events.insert(0, e);
        guests[e['id'] as String] = [];
        return _json(201, _withStats(e));
      case ('GET', [final id]):
        final e = find(id);
        return e == null ? _problem(404, 'not_found') : _json(200, _withStats(e));
      case ('POST', [final id, 'cancel']):
        final e = find(id);
        if (e == null) return _problem(404, 'not_found');
        e['status'] = 'cancelled';
        return _json(200, _withStats(e));
      case ('GET', [final id, 'guests']):
        if (find(id) == null) return _problem(404, 'not_found');
        // Like the server: by name.
        return _json(200, [...guests[id]!]..sort((a, b) => (a['name'] as String).toLowerCase().compareTo((b['name'] as String).toLowerCase())));
      case ('POST', [final id, 'guests']):
        if (find(id) == null) return _problem(404, 'not_found');
        final raw = ((body['phone'] as String?) ?? '').replaceAll(' ', '');
        final phone = raw.isEmpty ? null : (RegExp(r'^\d{9}$').hasMatch(raw) ? '+237$raw' : raw);
        if (phone != null && guests[id]!.any((g) => g['phone'] == phone)) return _problem(409, 'guest_exists');
        final g = {
          'id': 'g${guests.values.fold<int>(0, (n, l) => n + l.length) + 1}', 'name': body['name'], 'phone': phone,
          'category': body['category'] ?? '', 'table': body['table'] ?? '', 'places': body['places'] ?? 1,
          'invite_code': 'abcd${guests[id]!.length}efgh234', 'rsvp_status': 'pending', 'rsvp_places': 0, 'rsvp_note': '',
          'responded_at': null, 'checked_in_at': null,
        };
        guests[id]!.add(g);
        return _json(201, g);
      case ('DELETE', [final id, 'guests', final gid]):
        final before = guests[id]?.length ?? 0;
        guests[id]?.removeWhere((g) => g['id'] == gid);
        return (guests[id]?.length ?? 0) < before ? http.Response('', 204) : _problem(404, 'not_found');
    }
    return null;
  }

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
    if (r.url.path.startsWith('/v1/events')) {
      if (!authed) return _problem(401, 'unauthorized');
      final seg = r.url.pathSegments.skip(2).toList();
      return _events(r.method, seg, body) ?? _problem(404, 'not_found');
    }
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
