import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/api_error.dart';
import 'package:josent/api/models.dart';

import 'support/fake_api.dart';

void main() {
  Future<FakeApi> signedIn() async {
    final f = FakeApi();
    await f.api.requestCode('+237677451289', language: 'fr', channel: CodeChannel.sms);
    await f.api.verify('+237677451289', '123456', device: 'test');
    return f;
  }

  test('an expired access token is refreshed once, rotated, and the call retried', () async {
    final f = await signedIn();
    f.expireAccess();
    final before = (await f.store.readTokens())!.refresh;
    final user = await f.api.me();
    expect(user.phone, '+237677451289');
    final after = await f.store.readTokens();
    expect(after!.refresh, isNot(before));
    expect(f.requests.where((r) => r.url.path == '/v1/auth/refresh'), hasLength(1));
  });

  test('concurrent calls share one refresh', () async {
    final f = await signedIn();
    f.expireAccess();
    await Future.wait([f.api.me(), f.api.me(), f.api.me()]);
    expect(f.requests.where((r) => r.url.path == '/v1/auth/refresh'), hasLength(1));
  });

  test('a refused refresh ends the session', () async {
    final f = await signedIn();
    var expired = false;
    f.client.onSessionExpired = () => expired = true;
    f.expireAccess();
    f.validRefresh = 'revoked';
    await expectLater(f.api.me(), throwsA(isA<ApiException>().having((e) => e.status, 'status', 401)));
    expect(expired, isTrue);
    expect(await f.store.readTokens(), isNull);
  });

  test('errors carry the API code and the wait time', () async {
    final f = FakeApi()..lockNextVerify = true;
    await expectLater(
      f.api.verify('+237677451289', '000000', device: 't'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'rate_limited').having((e) => e.retryAfter, 'retryAfter', 900)),
    );
  });

  test('no network is its own error', () async {
    final f = FakeApi()..offline = true;
    await expectLater(
      f.api.requestCode('677451289', language: 'fr', channel: CodeChannel.sms),
      throwsA(isA<ApiException>().having((e) => e.isNetwork, 'isNetwork', isTrue)),
    );
  });

  test('profile update sends only the given fields', () async {
    final f = await signedIn();
    await f.api.updateProfile(language: 'en');
    expect(f.requests.last.body, '{"language":"en"}');
    final u = await f.api.updateProfile(name: 'Brenda', intents: [UserIntent.rentHall]);
    expect(f.requests.last.body, '{"name":"Brenda","intents":["rent_hall"]}');
    expect(u.onboarded, isTrue);
    expect((await f.store.readUser())!.name, 'Brenda');
  });
}
