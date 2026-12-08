import 'package:flutter_test/flutter_test.dart';
import 'package:josent/api/models.dart';
import 'package:josent/app/router.dart';
import 'package:josent/features/auth/auth_bloc.dart';

void main() {
  const newUser = User(id: 'u', phone: '+237677451289');
  final onboarded = User(id: 'u', phone: '+237677451289', onboardedAt: DateTime(2026));

  String? go(String at, {String? language = 'fr', AuthState auth = const AuthState.signedOut(), bool codeSent = false}) =>
      redirectFor(location: at, language: language, auth: auth, codeSent: codeSent);

  test('the session is checked first', () {
    expect(go(Routes.home, auth: const AuthState.unknown()), Routes.splash);
    expect(go(Routes.splash, auth: const AuthState.unknown()), isNull);
  });

  test('first launch asks the language', () {
    expect(go(Routes.welcome, language: null), Routes.language);
    expect(go(Routes.language, language: null), isNull);
    expect(go(Routes.language), Routes.welcome, reason: 'only until a language is chosen');
  });

  test('signed out: welcome and sign-in only; the code page needs a code', () {
    expect(go(Routes.splash), Routes.welcome);
    expect(go(Routes.home), Routes.welcome);
    expect(go(Routes.phone), isNull);
    expect(go(Routes.code), Routes.phone);
    expect(go(Routes.code, codeSent: true), isNull);
  });

  test('signed in: onboarding until done, then the app', () {
    expect(go(Routes.code, auth: const AuthState.signedIn(newUser)), Routes.onboarding);
    expect(go(Routes.home, auth: const AuthState.signedIn(newUser)), Routes.onboarding);
    expect(go(Routes.onboarding, auth: AuthState.signedIn(onboarded)), Routes.home);
    expect(go(Routes.welcome, auth: AuthState.signedIn(onboarded)), Routes.home);
    expect(go(Routes.profile, auth: AuthState.signedIn(onboarded)), isNull);
  });

  test('pages inside a tab are open; look-alike paths are not', () {
    final signedIn = AuthState.signedIn(onboarded);
    expect(go(Routes.newEvent, auth: signedIn), isNull);
    expect(go(Routes.event('e1'), auth: signedIn), isNull);
    expect(go('/eventsx', auth: signedIn), Routes.home);
    expect(go(Routes.event('e1')), Routes.welcome, reason: 'signed out');
  });
}
