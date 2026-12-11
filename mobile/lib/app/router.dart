import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/auth_bloc.dart';
import '../features/auth/code_page.dart';
import '../features/auth/language_page.dart';
import '../features/auth/phone_page.dart';
import '../features/auth/sign_in_cubit.dart';
import '../features/auth/welcome_page.dart';
import '../api/events_api.dart';
import '../features/events/event_page.dart';
import '../features/discover/discover_page.dart';
import '../features/discover/invitation_page.dart';
import '../features/discover/public_event_page.dart';
import '../features/events/new_event_page.dart';
import '../features/home/home_shell.dart';
import '../features/onboarding/onboarding_page.dart';
import '../features/settings/language_cubit.dart';
import 'splash_page.dart';
import 'transitions.dart';

abstract final class Routes {
  static const splash = '/splash';
  static const language = '/language';
  static const welcome = '/welcome';
  static const phone = '/welcome/phone';
  static const code = '/welcome/phone/code';
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const studio = '/studio';
  static const events = '/events';
  static const venues = '/venues';
  static const profile = '/profile';
  static const newEvent = '/events/new';
  static String event(String id) => '/events/$id';
  static const discover = '/home/discover';
  static String discoverEvent(String id) => '/home/discover/$id';

  /// A public event I joined, opened from the Events tab.
  static String attendingEvent(String id) => '/events/going/$id';

  /// A private invitation to my number, opened from the Events tab.
  static String invitation(String code) => '/events/invitation/$code';

  static const tabs = [home, studio, events, venues, profile];
  static const signedOutOnly = [welcome, phone, code];
}

/// Where the user may be, given what we know. Returns null to stay.
///
/// 1. Session not known yet → splash.  2. No language chosen → 1.0.
/// 3. Signed out → the welcome and sign-in pages (the code page only after a code was sent).
/// 4. Signed in, onboarding not done → 1.4.  5. Otherwise the app (a tab or a page inside one); the sign-in pages are closed.
String? redirectFor({required String location, required String? language, required AuthState auth, required bool codeSent}) {
  if (auth.status == AuthStatus.unknown) return location == Routes.splash ? null : Routes.splash;
  if (language == null) return location == Routes.language ? null : Routes.language;
  if (auth.status == AuthStatus.signedOut) {
    if (location == Routes.code && !codeSent) return Routes.phone;
    return Routes.signedOutOnly.contains(location) ? null : Routes.welcome;
  }
  if (!auth.user!.onboarded) return location == Routes.onboarding ? null : Routes.onboarding;
  return Routes.tabs.any((tab) => location == tab || location.startsWith('$tab/')) ? null : Routes.home;
}

GoRouter buildRouter({required LanguageCubit language, required AuthBloc auth, required SignInCubit signIn}) {
  return GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: _StreamsListenable([language.stream, auth.stream]),
    redirect: (context, state) => redirectFor(
      location: state.matchedLocation,
      language: language.state,
      auth: auth.state,
      codeSent: signIn.state.sentTo != null,
    ),
    routes: [
      GoRoute(path: Routes.splash, pageBuilder: (c, s) => motionPage(s, const SplashPage(), motion: PageMotion.fadeIn)),
      GoRoute(path: Routes.language, pageBuilder: (c, s) => motionPage(s, const LanguagePage(), motion: PageMotion.fadeIn)),
      GoRoute(
        path: Routes.welcome,
        pageBuilder: (c, s) => motionPage(s, const WelcomePage(), motion: PageMotion.fadeThrough),
        routes: [
          GoRoute(
            path: 'phone',
            pageBuilder: (c, s) => motionPage(s, const PhonePage()),
            routes: [GoRoute(path: 'code', pageBuilder: (c, s) => motionPage(s, const CodePage()))],
          ),
        ],
      ),
      GoRoute(path: Routes.onboarding, pageBuilder: (c, s) => motionPage(s, const OnboardingPage())),
      StatefulShellRoute(
        pageBuilder: (context, state, shell) => motionPage(state, HomeShell(shell: shell), motion: PageMotion.fadeThrough),
        navigatorContainerBuilder: (context, shell, children) => FadeThroughTabs(index: shell.currentIndex, children: children),
        branches: [
          for (final (path, tab) in [
            (Routes.home, HomeTab.home),
            (Routes.studio, HomeTab.studio),
            (Routes.events, HomeTab.events),
            (Routes.venues, HomeTab.venues),
            (Routes.profile, HomeTab.profile),
          ])
            StatefulShellBranch(routes: [
              GoRoute(
                path: path,
                pageBuilder: (c, s) => NoTransitionPage(key: s.pageKey, child: tabPage(tab)),
                routes: [
                  if (tab == HomeTab.home)
                    GoRoute(
                      path: 'discover',
                      pageBuilder: (c, s) => motionPage(s, const DiscoverPage()),
                      routes: [GoRoute(path: ':id', pageBuilder: (c, s) => motionPage(s, _publicEvent(s)))],
                    ),
                  if (tab == HomeTab.events) ...[
                    GoRoute(path: 'new', pageBuilder: (c, s) => motionPage(s, const NewEventPage())),
                    GoRoute(path: 'going/:id', pageBuilder: (c, s) => motionPage(s, _publicEvent(s))),
                    GoRoute(path: 'invitation/:code', pageBuilder: (c, s) => motionPage(s, InvitationPage(code: s.pathParameters['code']!))),
                    GoRoute(
                      path: ':id',
                      pageBuilder: (c, s) => motionPage(s, EventPage(id: s.pathParameters['id']!, initial: s.extra is Event ? s.extra! as Event : null)),
                    ),
                  ],
                ],
              ),
            ]),
        ],
      ),
    ],
  );
}

Widget _publicEvent(GoRouterState s) =>
    PublicEventPage(id: s.pathParameters['id']!, initial: s.extra is PublicEvent ? s.extra! as PublicEvent : null);

/// Tells the router to re-check redirects when any of the blocs changes.
class _StreamsListenable extends ChangeNotifier {
  _StreamsListenable(List<Stream<Object?>> streams) {
    for (final s in streams) {
      _subs.add(s.listen((_) => notifyListeners()));
    }
  }

  final _subs = <StreamSubscription<Object?>>[];

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
