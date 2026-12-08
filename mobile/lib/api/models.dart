/// What a user is here for (onboarding, screen 1.4). Matches the API's UserIntent.
enum UserIntent {
  organise('organise'),
  rentHall('rent_hall'),
  provideServices('provide_services'),
  institution('institution');

  const UserIntent(this.wire);
  final String wire;

  static UserIntent? fromWire(String s) => values.where((i) => i.wire == s).firstOrNull;
}

class User {
  const User({
    required this.id,
    required this.phone,
    this.name = '',
    this.language = 'fr',
    this.city = '',
    this.intents = const [],
    this.onboardedAt,
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'] as String,
        phone: j['phone'] as String,
        name: (j['name'] as String?) ?? '',
        language: (j['language'] as String?) ?? 'fr',
        city: (j['city'] as String?) ?? '',
        intents: [for (final s in (j['intents'] as List?) ?? const []) ?UserIntent.fromWire(s as String)],
        onboardedAt: j['onboarded_at'] == null ? null : DateTime.parse(j['onboarded_at'] as String),
      );

  final String id;

  /// E.164, e.g. +237677451289.
  final String phone;
  final String name;
  final String language;
  final String city;
  final List<UserIntent> intents;

  /// Null until onboarding was completed or skipped.
  final DateTime? onboardedAt;

  bool get onboarded => onboardedAt != null;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'name': name,
        'language': language,
        'city': city,
        'intents': [for (final i in intents) i.wire],
        'onboarded_at': onboardedAt?.toUtc().toIso8601String(),
      };
}

class Tokens {
  const Tokens({required this.access, required this.refresh});

  factory Tokens.fromJson(Map<String, dynamic> j) =>
      Tokens(access: j['access_token'] as String, refresh: j['refresh_token'] as String);

  final String access;
  final String refresh;
}

enum CodeChannel { sms, whatsapp }
