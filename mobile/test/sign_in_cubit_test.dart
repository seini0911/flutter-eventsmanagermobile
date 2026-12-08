import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/models.dart';
import 'package:josent/features/auth/sign_in_cubit.dart';

import 'support/fake_api.dart';

void main() {
  late FakeApi f;
  late DateTime now;
  late SignInCubit cubit;

  setUp(() {
    f = FakeApi();
    now = DateTime(2026, 12, 8, 10);
    cubit = SignInCubit(f.api, now: () => now);
  });
  tearDown(() => cubit.close());

  test('sends the code with the language and channel, then counts down to resend', () async {
    cubit.phoneChanged('6 77 45 12 89');
    cubit.channelChanged(CodeChannel.whatsapp);
    expect(await cubit.requestCode(language: 'en'), isTrue);
    expect(f.codesSent.single, {'phone': '+237677451289', 'language': 'en', 'channel': 'whatsapp'});
    expect(cubit.state.sentTo, '+237677451289');
    expect(cubit.canResend, isFalse);
    now = now.add(const Duration(seconds: 60));
    expect(cubit.canResend, isTrue);
  });

  test('does not send an incomplete number', () async {
    cubit.phoneChanged('6 77 45');
    expect(await cubit.requestCode(language: 'fr'), isFalse);
    expect(f.codesSent, isEmpty);
  });

  test('a wrong code is reported and cleared; the right one signs in', () async {
    cubit.phoneChanged('677451289');
    await cubit.requestCode(language: 'fr');
    cubit.codeChanged('000000');
    expect(await cubit.verify(device: 't'), isNull);
    expect(cubit.state.error, SignInError.invalidCode);
    expect(cubit.state.code, '');
    expect(cubit.state.attempt, 1);

    cubit.codeChanged('123456');
    final user = await cubit.verify(device: 't');
    expect(user?.phone, '+237677451289');
    expect(cubit.state.sentTo, isNull, reason: 'the flow is forgotten once signed in');
  });

  test('a lock blocks verification until the wait is over', () async {
    cubit.phoneChanged('677451289');
    await cubit.requestCode(language: 'fr');
    f.lockNextVerify = true;
    cubit.codeChanged('123456');
    await cubit.verify(device: 't');
    expect(cubit.state.error, SignInError.rateLimited);
    expect(cubit.isLocked, isTrue);
    expect(await cubit.verify(device: 't'), isNull);
    now = now.add(const Duration(seconds: 901));
    expect(cubit.isLocked, isFalse);
  });

  test('resend by the other channel switches the channel', () async {
    cubit.phoneChanged('677451289');
    await cubit.requestCode(language: 'fr');
    expect(await cubit.resend(language: 'fr', channel: CodeChannel.whatsapp), isFalse, reason: 'cooldown');
    now = now.add(const Duration(seconds: 61));
    expect(await cubit.resend(language: 'fr', channel: CodeChannel.whatsapp), isTrue);
    expect(f.codesSent.last['channel'], 'whatsapp');
  });
}
