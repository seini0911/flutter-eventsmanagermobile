import 'package:flutter_test/flutter_test.dart';
import 'package:josent/features/auth/error_text.dart';
import 'package:josent/features/auth/sign_in_cubit.dart';
import 'package:josent/l10n/gen/app_localizations_en.dart';

void main() {
  final t = L10nEn();
  final now = DateTime(2026, 12, 8, 10);

  test('a wait counts down and disappears when over', () {
    final s = SignInState(error: SignInError.rateLimited, retryAt: now.add(const Duration(seconds: 42)));
    expect(signInErrorText(t, visibleError(s, now)!, retryAt: s.retryAt, now: now), 'Too many attempts. Try again in 00:42.');
    expect(visibleError(s, now.add(const Duration(seconds: 42))), isNull);
  });

  test('other errors stay until the user acts', () {
    const s = SignInState(error: SignInError.invalidCode);
    expect(visibleError(s, now.add(const Duration(days: 1))), SignInError.invalidCode);
  });

  test('seconds round up', () {
    expect(secondsUntil(now.add(const Duration(milliseconds: 200)), now), 1);
    expect(secondsUntil(now.add(const Duration(seconds: 42)), now), 42);
  });

  test('mm:ss', () {
    expect(mmss(0), '00:00');
    expect(mmss(75), '01:15');
    expect(mmss(-3), '00:00');
  });
}
