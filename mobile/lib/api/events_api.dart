import 'api_client.dart';

/// Kinds of private event (screen 3.1). Matches the API's EventType.
enum EventType {
  wedding,
  dot,
  birthday,
  baptism,
  funeral,
  corporate,
  other;

  static EventType fromWire(String s) => values.where((t) => t.name == s).firstOrNull ?? other;
}

enum RsvpStatus {
  pending,
  attending,
  declined;

  static RsvpStatus fromWire(String s) => values.where((t) => t.name == s).firstOrNull ?? pending;
}

/// One moment of the programme: the dot, the civil wedding, the reception…
class EventPart {
  const EventPart({required this.name, required this.startsAt, this.place = ''});

  factory EventPart.fromJson(Map<String, dynamic> j) =>
      EventPart(name: j['name'] as String, place: (j['place'] as String?) ?? '', startsAt: DateTime.parse(j['starts_at'] as String).toLocal());

  final String name;
  final String place;
  final DateTime startsAt;

  Map<String, dynamic> toJson() => {'name': name, 'place': place, 'starts_at': startsAt.toUtc().toIso8601String()};
}

/// Reply counts for the dashboard (screen 3.4).
class EventStats {
  const EventStats({
    this.guests = 0,
    this.places = 0,
    this.attending = 0,
    this.attendingPlaces = 0,
    this.declined = 0,
    this.pending = 0,
    this.checkedIn = 0,
  });

  factory EventStats.fromJson(Map<String, dynamic> j) => EventStats(
    guests: j['guests'] as int,
    places: j['places'] as int,
    attending: j['attending'] as int,
    attendingPlaces: j['attending_places'] as int,
    declined: j['declined'] as int,
    pending: j['pending'] as int,
    checkedIn: j['checked_in'] as int,
  );

  final int guests, places, attending, attendingPlaces, declined, pending, checkedIn;

  /// Share of guests who replied, 0..1.
  double get replyRate => guests == 0 ? 0 : (attending + declined) / guests;
}

/// A city events are listed in (from `/v1/cities`).
class City {
  const City({required this.slug, required this.name, this.region = '', required this.lat, required this.lng});

  factory City.fromJson(Map<String, dynamic> j) => City(
    slug: j['slug'] as String,
    name: j['name'] as String,
    region: (j['region'] as String?) ?? '',
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
  );

  final String slug;
  final String name;
  final String region;
  final double lat;
  final double lng;
}

/// The city an event is listed in.
class CityRef {
  const CityRef(this.slug, this.name);

  static CityRef? fromJson(Object? j) => j is Map<String, dynamic> ? CityRef(j['slug'] as String, j['name'] as String) : null;

  final String slug;
  final String name;
}

/// A position on the map.
typedef GeoPoint = ({double lat, double lng});

class Event {
  const Event({
    required this.id,
    required this.type,
    required this.title,
    required this.parts,
    this.message = '',
    this.cancelled = false,
    this.isPublic = false,
    this.city,
    this.capacity,
    this.stats = const EventStats(),
  });

  factory Event.fromJson(Map<String, dynamic> j) => Event(
    id: j['id'] as String,
    type: EventType.fromWire(j['type'] as String),
    title: j['title'] as String,
    message: (j['message'] as String?) ?? '',
    parts: [for (final p in j['parts'] as List) EventPart.fromJson(p as Map<String, dynamic>)],
    cancelled: j['status'] == 'cancelled',
    isPublic: j['visibility'] == 'public',
    city: CityRef.fromJson(j['city']),
    capacity: j['capacity'] as int?,
    stats: EventStats.fromJson(j['stats'] as Map<String, dynamic>),
  );

  final String id;
  final EventType type;
  final String title;
  final String message;
  final List<EventPart> parts;
  final bool cancelled;

  /// Listed in its city for anyone to find and join.
  final bool isPublic;
  final CityRef? city;
  final int? capacity;
  final EventStats stats;

  DateTime? get startsAt => parts.isEmpty ? null : parts.first.startsAt;
}

class Guest {
  const Guest({
    required this.id,
    required this.name,
    required this.inviteCode,
    this.phone,
    this.category = '',
    this.table = '',
    this.places = 1,
    this.rsvp = RsvpStatus.pending,
    this.rsvpPlaces = 0,
    this.rsvpNote = '',
  });

  factory Guest.fromJson(Map<String, dynamic> j) => Guest(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
    category: (j['category'] as String?) ?? '',
    table: (j['table'] as String?) ?? '',
    places: j['places'] as int,
    inviteCode: j['invite_code'] as String,
    rsvp: RsvpStatus.fromWire(j['rsvp_status'] as String),
    rsvpPlaces: (j['rsvp_places'] as int?) ?? 0,
    rsvpNote: (j['rsvp_note'] as String?) ?? '',
  );

  final String id;
  final String name;
  final String? phone;
  final String category;
  final String table;
  final int places;
  final String inviteCode;
  final RsvpStatus rsvp;
  final int rsvpPlaces;
  final String rsvpNote;
}

/// What anyone sees of a public event.
class PublicEvent {
  const PublicEvent({
    required this.id,
    required this.type,
    required this.title,
    required this.parts,
    required this.city,
    required this.host,
    this.message = '',
    this.cancelled = false,
    this.distanceKm,
    this.going = 0,
    this.capacity,
    this.spotsLeft,
  });

  factory PublicEvent.fromJson(Map<String, dynamic> j) => PublicEvent(
    id: j['id'] as String,
    type: EventType.fromWire(j['type'] as String),
    title: j['title'] as String,
    message: (j['message'] as String?) ?? '',
    parts: [for (final p in j['parts'] as List) EventPart.fromJson(p as Map<String, dynamic>)],
    cancelled: j['status'] == 'cancelled',
    city: CityRef.fromJson(j['city'])!,
    host: (j['host'] as String?) ?? '',
    distanceKm: (j['distance_km'] as num?)?.toDouble(),
    going: (j['going'] as int?) ?? 0,
    capacity: j['capacity'] as int?,
    spotsLeft: j['spots_left'] as int?,
  );

  final String id;
  final EventType type;
  final String title;
  final String message;
  final List<EventPart> parts;
  final bool cancelled;
  final CityRef city;
  final String host;
  final double? distanceKm;

  /// Confirmed places.
  final int going;
  final int? capacity;
  final int? spotsLeft;

  DateTime? get startsAt => parts.isEmpty ? null : parts.first.startsAt;
  bool get full => spotsLeft == 0;

  /// The same event with a distance (the detail call has no position to measure from).
  PublicEvent withDistance(double? km) => PublicEvent(
    id: id,
    type: type,
    title: title,
    parts: parts,
    city: city,
    host: host,
    message: message,
    cancelled: cancelled,
    distanceKm: km,
    going: going,
    capacity: capacity,
    spotsLeft: spotsLeft,
  );
}

/// My place at an event.
class Attendance {
  const Attendance({required this.inviteCode, required this.rsvp, this.places = 0});

  factory Attendance.fromJson(Map<String, dynamic> j) => Attendance(
    inviteCode: j['invite_code'] as String,
    rsvp: RsvpStatus.fromWire(j['rsvp_status'] as String),
    places: (j['rsvp_places'] as int?) ?? 0,
  );

  final String inviteCode;
  final RsvpStatus rsvp;
  final int places;
}

/// An event I am a guest of: a public event I joined, or a private
/// invitation sent to my phone number.
class Participation {
  const Participation({
    required this.inviteCode,
    required this.eventId,
    required this.type,
    required this.title,
    required this.parts,
    required this.host,
    this.rsvp = RsvpStatus.pending,
    this.rsvpPlaces = 0,
    this.places = 1,
    this.cancelled = false,
    this.isPublic = false,
    this.city,
  });

  factory Participation.fromJson(Map<String, dynamic> j) {
    final e = j['event'] as Map<String, dynamic>;
    return Participation(
      inviteCode: j['invite_code'] as String,
      rsvp: RsvpStatus.fromWire(j['rsvp_status'] as String),
      rsvpPlaces: (j['rsvp_places'] as int?) ?? 0,
      places: (j['places'] as int?) ?? 1,
      eventId: e['id'] as String,
      type: EventType.fromWire(e['type'] as String),
      title: e['title'] as String,
      parts: [for (final p in e['parts'] as List) EventPart.fromJson(p as Map<String, dynamic>)],
      cancelled: e['status'] == 'cancelled',
      isPublic: e['visibility'] == 'public',
      city: CityRef.fromJson(e['city']),
      host: (e['host'] as String?) ?? '',
    );
  }

  final String inviteCode;
  final String eventId;
  final EventType type;
  final String title;
  final List<EventPart> parts;
  final String host;
  final RsvpStatus rsvp;
  final int rsvpPlaces;
  final int places;
  final bool cancelled;
  final bool isPublic;
  final CityRef? city;

  DateTime? get startsAt => parts.isEmpty ? null : parts.first.startsAt;
}

/// A personal invitation, as the guest sees it (`/v1/invitations/{code}`).
class Invitation {
  const Invitation({
    required this.type,
    required this.title,
    required this.parts,
    required this.host,
    required this.guestName,
    this.message = '',
    this.cancelled = false,
    this.places = 1,
    this.table = '',
    this.rsvp = RsvpStatus.pending,
    this.rsvpPlaces = 0,
    this.rsvpNote = '',
  });

  factory Invitation.fromJson(Map<String, dynamic> j) {
    final e = j['event'] as Map<String, dynamic>, g = j['guest'] as Map<String, dynamic>;
    return Invitation(
      type: EventType.fromWire(e['type'] as String),
      title: e['title'] as String,
      message: (e['message'] as String?) ?? '',
      parts: [for (final p in e['parts'] as List) EventPart.fromJson(p as Map<String, dynamic>)],
      cancelled: e['status'] == 'cancelled',
      host: (e['host'] as String?) ?? '',
      guestName: g['name'] as String,
      places: (g['places'] as int?) ?? 1,
      table: (g['table'] as String?) ?? '',
      rsvp: RsvpStatus.fromWire(g['rsvp_status'] as String),
      rsvpPlaces: (g['rsvp_places'] as int?) ?? 0,
      rsvpNote: (g['rsvp_note'] as String?) ?? '',
    );
  }

  final EventType type;
  final String title;
  final String message;
  final List<EventPart> parts;
  final bool cancelled;
  final String host;
  final String guestName;
  final int places;
  final String table;
  final RsvpStatus rsvp;
  final int rsvpPlaces;
  final String rsvpNote;
}

/// The guest page's address: `--dart-define=WEB_BASE_URL=…`, else the local stack.
String defaultWebUrl() {
  const fromEnv = String.fromEnvironment('WEB_BASE_URL');
  return fromEnv.isNotEmpty ? fromEnv : 'http://localhost:13000';
}

/// Events, guests and invitations (flows 3 and 4).
class EventsApi {
  EventsApi(this.client, {String? webBaseUrl}) : webBaseUrl = webBaseUrl ?? defaultWebUrl();

  final ApiClient client;

  /// Where guest pages live: an invitation link is `$webBaseUrl/i/<code>`.
  final String webBaseUrl;

  String invitationLink(Guest g) => '$webBaseUrl/i/${g.inviteCode}';

  Future<List<Event>> mine() async => [for (final j in await client.list('/v1/events')) Event.fromJson(j)];

  Future<Event> get(String id) async => Event.fromJson((await client.call('GET', '/v1/events/$id', auth: true))!);

  Future<Event> create({
    required EventType type,
    required String title,
    String message = '',
    required List<EventPart> parts,
    bool isPublic = false,
    String? city,
    GeoPoint? at,
    int? capacity,
  }) async => Event.fromJson(
    (await client.call(
      'POST',
      '/v1/events',
      auth: true,
      body: {
        'type': type.name,
        'title': title,
        'message': message,
        'parts': [for (final p in parts) p.toJson()],
        'visibility': isPublic ? 'public' : 'private',
        if (isPublic && city != null) 'city': city,
        if (isPublic && at != null) ...{'lat': at.lat, 'lng': at.lng},
        if (isPublic && capacity != null) 'capacity': capacity,
      },
    ))!,
  );

  Future<Event> cancel(String id) async => Event.fromJson((await client.call('POST', '/v1/events/$id/cancel', auth: true))!);

  Future<List<Guest>> guests(String eventId) async => [for (final j in await client.list('/v1/events/$eventId/guests')) Guest.fromJson(j)];

  Future<Guest> addGuest(String eventId, {required String name, String phone = '', int places = 1, String category = '', String table = ''}) async =>
      Guest.fromJson(
        (await client.call(
          'POST',
          '/v1/events/$eventId/guests',
          auth: true,
          body: {'name': name, 'phone': phone, 'places': places, 'category': category, 'table': table},
        ))!,
      );

  Future<void> removeGuest(String eventId, String guestId) => client.callJson('DELETE', '/v1/events/$eventId/guests/$guestId', auth: true);

  // ---- discovery (public events) and the events I am a guest of ----

  Future<List<City>> cities() async => [for (final j in await client.list('/v1/cities', auth: false)) City.fromJson(j)];

  /// Public events, those near [at] (or [city]) first.
  Future<List<PublicEvent>> discover({GeoPoint? at, String? city, EventType? type, String q = ''}) async {
    final query = {
      if (at != null) ...{'lat': '${at.lat}', 'lng': '${at.lng}'},
      if (at == null && city != null) 'city': city,
      if (type != null) 'type': type.name,
      if (q.trim().isNotEmpty) 'q': q.trim(),
    };
    final path = Uri(path: '/v1/discover', queryParameters: query.isEmpty ? null : query).toString();
    return [for (final j in await client.list(path, auth: false)) PublicEvent.fromJson(j)];
  }

  Future<PublicEvent> publicEvent(String id) async => PublicEvent.fromJson((await client.call('GET', '/v1/discover/$id'))!);

  Future<Attendance> join(String id, {required int places}) async =>
      Attendance.fromJson((await client.call('POST', '/v1/discover/$id/join', auth: true, body: {'places': places}))!);

  Future<Attendance> leave(String id) async => Attendance.fromJson((await client.call('POST', '/v1/discover/$id/leave', auth: true))!);

  Future<List<Participation>> participations() async => [for (final j in await client.list('/v1/participations')) Participation.fromJson(j)];

  Future<Invitation> invitation(String code) async => Invitation.fromJson((await client.call('GET', '/v1/invitations/$code'))!);

  Future<Invitation> reply(String code, {required bool attending, int places = 0}) async => Invitation.fromJson(
    (await client.call('POST', '/v1/invitations/$code/rsvp', body: {'status': attending ? 'attending' : 'declined', 'places': places}))!,
  );

  String invitationLinkFor(String code) => '$webBaseUrl/i/$code';
}
