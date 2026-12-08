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

class Event {
  const Event({
    required this.id,
    required this.type,
    required this.title,
    required this.parts,
    this.message = '',
    this.cancelled = false,
    this.stats = const EventStats(),
  });

  factory Event.fromJson(Map<String, dynamic> j) => Event(
    id: j['id'] as String,
    type: EventType.fromWire(j['type'] as String),
    title: j['title'] as String,
    message: (j['message'] as String?) ?? '',
    parts: [for (final p in j['parts'] as List) EventPart.fromJson(p as Map<String, dynamic>)],
    cancelled: j['status'] == 'cancelled',
    stats: EventStats.fromJson(j['stats'] as Map<String, dynamic>),
  );

  final String id;
  final EventType type;
  final String title;
  final String message;
  final List<EventPart> parts;
  final bool cancelled;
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

  Future<Event> create({required EventType type, required String title, String message = '', required List<EventPart> parts}) async => Event.fromJson(
    (await client.call(
      'POST',
      '/v1/events',
      auth: true,
      body: {
        'type': type.name,
        'title': title,
        'message': message,
        'parts': [for (final p in parts) p.toJson()],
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
}
