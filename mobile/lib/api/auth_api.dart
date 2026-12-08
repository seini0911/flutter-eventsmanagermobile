import 'api_client.dart';
import 'models.dart';

/// Sign-in by phone and one-time code, and the signed-in user's profile.
class AuthApi {
  AuthApi(this.client);

  final ApiClient client;

  /// Sends a code; returns the phone in E.164 form and the seconds before a new code may be sent.
  Future<({String phone, int resendAfter})> requestCode(String phone, {required String language, required CodeChannel channel}) async {
    final r = await client.call('POST', '/v1/auth/otp/request', body: {'phone': phone, 'language': language, 'channel': channel.name});
    return (phone: r!['phone'] as String, resendAfter: (r['resend_after'] as num?)?.toInt() ?? 60);
  }

  /// Checks the code and opens a session, kept in the session store.
  Future<User> verify(String phone, String code, {required String device}) async {
    final r = await client.call('POST', '/v1/auth/otp/verify', body: {'phone': phone, 'code': code, 'device': device});
    await client.store.writeTokens(Tokens.fromJson(r!['tokens'] as Map<String, dynamic>));
    final user = User.fromJson(r['user'] as Map<String, dynamic>);
    await client.store.writeUser(user);
    return user;
  }

  Future<User> me() async {
    final user = User.fromJson((await client.call('GET', '/v1/me', auth: true))!);
    await client.store.writeUser(user);
    return user;
  }

  /// Changes only the fields given. The first change also marks onboarding as done.
  Future<User> updateProfile({String? name, String? language, String? city, List<UserIntent>? intents}) async {
    final user = User.fromJson((await client.call('PATCH', '/v1/me', auth: true, body: {
      'name': ?name,
      'language': ?language,
      'city': ?city,
      if (intents != null) 'intents': [for (final i in intents) i.wire],
    }))!);
    await client.store.writeUser(user);
    return user;
  }

  /// Ends the session on the server (best effort) and forgets it here.
  Future<void> signOut() async {
    try {
      await client.call('POST', '/v1/auth/logout', auth: true);
    } on Object {
      // Offline or already expired: the local session is cleared anyway.
    }
    await client.store.clear();
  }
}
