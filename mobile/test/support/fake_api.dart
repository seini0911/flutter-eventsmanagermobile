import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:josent/api/api_client.dart';
import 'package:josent/api/auth_api.dart';
import 'package:josent/api/models.dart';
import 'package:josent/api/token_store.dart';
import 'package:josent/features/discover/location.dart';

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

  /// The device's position: Akwa, Douala, unless a test says otherwise.
  final location = FakeLocation();

  /// Cities events can be listed in.
  final cities = <Map<String, dynamic>>[
    {'slug': 'douala', 'name': 'Douala', 'region': 'Littoral', 'lat': 4.0511, 'lng': 9.7679},
    {'slug': 'kribi', 'name': 'Kribi', 'region': 'Sud', 'lat': 2.9395, 'lng': 9.91},
    {'slug': 'yaounde', 'name': 'Yaoundé', 'region': 'Centre', 'lat': 3.848, 'lng': 11.5021},
  ];

  /// Other people's public events, in the order discover returns them.
  final publicEvents = <Map<String, dynamic>>[];

  /// My place at public events, by event id.
  final attendance = <String, Map<String, dynamic>>{};

  /// Private invitations sent to my number, by invite code.
  final invitations = <String, Map<String, dynamic>>{};

  /// The query of the last discover call.
  Map<String, String>? lastDiscover;

  /// Adds someone else's public event.
  void addPublicEvent(String id, String title, {String type = 'other', String city = 'douala', double? km, int? capacity, int going = 0}) {
    final c = cities.firstWhere((x) => x['slug'] == city);
    publicEvents.add({
      'id': id, 'type': type, 'title': title, 'message': 'Venez nombreux !', 'status': 'active',
      'parts': [{'name': 'Concert', 'place': 'Esplanade', 'starts_at': '2027-01-16T18:00:00Z'}], 'starts_at': '2027-01-16T18:00:00Z',
      'city': {'slug': c['slug'], 'name': c['name']}, 'lat': c['lat'], 'lng': c['lng'], 'distance_km': km, 'host': 'Awa',
      'going': going, 'capacity': capacity, 'spots_left': capacity == null ? null : capacity - going,
    });
  }

  /// A private invitation to my number from someone else.
  void addInvitation(String code, String title, {int places = 2}) {
    invitations[code] = {
      'event': {
        'id': 'p-$code', 'type': 'wedding', 'title': title, 'message': 'Nous serions heureux de vous compter parmi nous.', 'status': 'active',
        'parts': [{'name': 'Réception', 'place': 'Hôtel Akwa Palace', 'starts_at': '2027-02-20T18:00:00Z'}], 'host': 'Junior',
        'starts_at': '2027-02-20T18:00:00Z', 'visibility': 'private', 'city': null,
      },
      'guest': {'name': 'Brenda', 'places': places, 'table': '7', 'rsvp_status': 'pending', 'rsvp_places': 0, 'rsvp_note': ''},
    };
  }

  http.Response? _discover(String method, List<String> seg, Map<String, dynamic> body, Map<String, String> query, bool authed) {
    Map<String, dynamic>? find(String id) => publicEvents.where((e) => e['id'] == id).firstOrNull;
    switch ((method, seg)) {
      case ('GET', []):
        lastDiscover = query;
        final q = (query['q'] ?? '').toLowerCase();
        return _json(200, [
          for (final e in publicEvents)
            if (q.isEmpty || (e['title'] as String).toLowerCase().contains(q)) if (query['type'] == null || e['type'] == query['type']) e,
        ]);
      case ('GET', [final id]):
        final e = find(id);
        return e == null ? _problem(404, 'not_found') : _json(200, e);
      case ('POST', [final id, final action]):
        if (!authed) return _problem(401, 'unauthorized');
        final e = find(id);
        if (e == null) return _problem(404, 'not_found');
        final before = attendance[id]?['rsvp_status'] == 'attending' ? attendance[id]!['rsvp_places'] as int : 0;
        final places = action == 'join' ? body['places'] as int : 0;
        final cap = e['capacity'] as int?;
        if (cap != null && (e['going'] as int) - before + places > cap) return _problem(409, 'event_full');
        attendance[id] = {'invite_code': 'pub${id}code1', 'rsvp_status': action == 'join' ? 'attending' : 'declined', 'rsvp_places': places};
        e['going'] = (e['going'] as int) - before + places;
        if (cap != null) e['spots_left'] = cap - (e['going'] as int);
        return _json(200, attendance[id]!);
    }
    return null;
  }

  List<Map<String, dynamic>> _participations() => [
    for (final MapEntry(key: id, value: a) in attendance.entries)
      {
        ...a,
        'places': a['rsvp_places'],
        'event': {
          for (final k in ['id', 'type', 'title', 'parts', 'starts_at', 'status', 'city', 'host']) k: publicEvents.firstWhere((e) => e['id'] == id)[k],
          'visibility': 'public',
        },
      },
    for (final MapEntry(key: code, value: inv) in invitations.entries)
      {
        'invite_code': code,
        'rsvp_status': inv['guest']['rsvp_status'],
        'rsvp_places': inv['guest']['rsvp_places'],
        'places': inv['guest']['places'],
        'event': inv['event'],
      },
  ];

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
          'visibility': body['visibility'] ?? 'private',
          'city': body['city'] == null ? null : {'slug': body['city'], 'name': cities.firstWhere((c) => c['slug'] == body['city'])['name']},
          'lat': body['lat'], 'lng': body['lng'], 'capacity': body['capacity'],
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
    if (r.url.path.startsWith('/v1/discover')) {
      return _discover(r.method, r.url.pathSegments.skip(2).toList(), body, r.url.queryParameters, authed) ?? _problem(404, 'not_found');
    }
    if (r.url.path.startsWith('/v1/invitations/')) {
      final seg = r.url.pathSegments.skip(2).toList();
      final inv = invitations[seg.first];
      if (inv == null) return _problem(404, 'not_found');
      if (r.method == 'POST') {
        final g = inv['guest'] as Map<String, dynamic>;
        g['rsvp_status'] = body['status'];
        g['rsvp_places'] = body['status'] == 'attending' ? body['places'] : 0;
      }
      return _json(200, {'event': inv['event'], 'guest': inv['guest']});
    }
    switch ((r.method, r.url.path)) {
      case ('GET', '/v1/cities'):
        return _json(200, cities);
      case ('GET', '/v1/participations'):
        if (!authed) return _problem(401, 'unauthorized');
        return _json(200, _participations());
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

/// A device position for tests; [result] decides what it answers.
class FakeLocation implements LocationSource {
  LocationResult result = const LocationResult.found((lat: 4.05, lng: 9.70));
  int asked = 0;
  int settingsOpened = 0;

  @override
  Future<LocationResult> current() async {
    asked++;
    return result;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}
