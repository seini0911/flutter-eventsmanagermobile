import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/models.dart';
import 'package:josent/features/auth/auth_bloc.dart';

import 'support/fake_api.dart';

void main() {
  Future<AuthState> start(FakeApi f) async {
    final b = AuthBloc(f.api)..add(const AuthStarted());
    final s = await b.stream.firstWhere((s) => s.status != AuthStatus.unknown);
    await Future<void>.delayed(Duration.zero);
    final last = b.state;
    await b.close();
    return s.status == AuthStatus.signedOut ? s : last;
  }

  Future<FakeApi> signedIn() async {
    final f = FakeApi();
    await f.api.requestCode('677451289', language: 'fr', channel: CodeChannel.sms);
    await f.api.verify('+237677451289', '123456', device: 't');
    return f;
  }

  test('no saved session: signed out', () async {
    expect((await start(FakeApi())).status, AuthStatus.signedOut);
  });

  test('a saved session is restored and refreshed from the server', () async {
    final f = await signedIn();
    f.user = {...f.user!, 'name': 'Brenda'};
    final s = await start(f);
    expect(s.status, AuthStatus.signedIn);
    expect(s.user!.name, 'Brenda');
  });

  test('offline at launch: the saved user is kept', () async {
    final f = await signedIn();
    f.offline = true;
    final s = await start(f);
    expect(s.status, AuthStatus.signedIn);
    expect(await f.store.readTokens(), isNotNull);
  });

  test('a revoked session signs out and is forgotten', () async {
    final f = await signedIn();
    f.validAccess = f.validRefresh = null;
    final s = await start(f);
    expect(s.status, AuthStatus.signedOut);
    expect(await f.store.readTokens(), isNull);
  });
}
