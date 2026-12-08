import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'models.dart';

/// Keeps the session (tokens and the last known user) between launches.
abstract interface class SessionStore {
  Future<Tokens?> readTokens();
  Future<void> writeTokens(Tokens t);
  Future<User?> readUser();
  Future<void> writeUser(User u);
  Future<void> clear();
}

/// The platform's secure storage: Keychain on iOS, Keystore-backed on Android.
class SecureSessionStore implements SessionStore {
  SecureSessionStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _s;
  static const _access = 'access_token', _refresh = 'refresh_token', _user = 'user';

  @override
  Future<Tokens?> readTokens() async {
    final a = await _s.read(key: _access), r = await _s.read(key: _refresh);
    return a == null || r == null ? null : Tokens(access: a, refresh: r);
  }

  @override
  Future<void> writeTokens(Tokens t) async {
    await _s.write(key: _access, value: t.access);
    await _s.write(key: _refresh, value: t.refresh);
  }

  @override
  Future<User?> readUser() async {
    final s = await _s.read(key: _user);
    if (s == null) return null;
    try {
      return User.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } on Object {
      return null; // an older format: fetch it again
    }
  }

  @override
  Future<void> writeUser(User u) => _s.write(key: _user, value: jsonEncode(u.toJson()));

  @override
  Future<void> clear() => _s.deleteAll();
}

/// For tests and previews.
class MemorySessionStore implements SessionStore {
  Tokens? tokens;
  User? user;

  @override
  Future<Tokens?> readTokens() async => tokens;
  @override
  Future<void> writeTokens(Tokens t) async => tokens = t;
  @override
  Future<User?> readUser() async => user;
  @override
  Future<void> writeUser(User u) async => user = u;
  @override
  Future<void> clear() async {
    tokens = null;
    user = null;
  }
}
