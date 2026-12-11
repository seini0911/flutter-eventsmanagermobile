import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import '../api/auth_api.dart';
import '../api/events_api.dart';
import '../features/discover/discover_cubit.dart';
import '../features/discover/location.dart';
import '../features/events/events_cubit.dart';
import '../features/events/participations_cubit.dart';
import '../design/design.dart';
import '../features/auth/auth_bloc.dart';
import '../features/auth/sign_in_cubit.dart';
import '../features/settings/language_cubit.dart';
import '../l10n/gen/app_localizations.dart';
import 'router.dart';

/// The app: language, session and sign-in state above a router that sends
/// the user where they belong (see [redirectFor]).
class JosentApp extends StatefulWidget {
  const JosentApp({super.key, required this.api, required this.language, this.events, this.location = const DeviceLocation()});

  final AuthApi api;

  /// Defaults to the events API on the same connection as [api].
  final EventsApi? events;
  final LanguageCubit language;

  /// Where the user is, for "events near me".
  final LocationSource location;

  @override
  State<JosentApp> createState() => _JosentAppState();
}

class _JosentAppState extends State<JosentApp> {
  late final AuthBloc _auth = AuthBloc(widget.api)..add(const AuthStarted());
  late final SignInCubit _signIn = SignInCubit(widget.api);
  late final EventsApi _eventsApi = widget.events ?? EventsApi(widget.api.client);
  late final EventsCubit _events = EventsCubit(_eventsApi);
  late final ParticipationsCubit _participations = ParticipationsCubit(_eventsApi);
  late final DiscoverCubit _discover = DiscoverCubit(_eventsApi, widget.location);
  late final GoRouter _router = buildRouter(language: widget.language, auth: _auth, signIn: _signIn);

  @override
  void dispose() {
    _router.dispose();
    _signIn.close();
    _events.close();
    _participations.close();
    _discover.close();
    _auth.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [RepositoryProvider.value(value: widget.api), RepositoryProvider.value(value: _eventsApi)],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: widget.language),
          BlocProvider.value(value: _auth),
          BlocProvider.value(value: _signIn),
          BlocProvider.value(value: _events),
          BlocProvider.value(value: _participations),
          BlocProvider.value(value: _discover),
        ],
        child: BlocBuilder<LanguageCubit, String?>(
          builder: (context, language) => MaterialApp.router(
            title: 'JOSENT',
            debugShowCheckedModeBanner: false,
            theme: JosentTheme.light(),
            darkTheme: JosentTheme.dark(),
            themeMode: ThemeMode.system,
            locale: language == null ? null : Locale(language),
            supportedLocales: L10n.supportedLocales,
            localizationsDelegates: const [
              L10n.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            localeResolutionCallback: (device, supported) => Locale(language ?? LanguageCubit.suggested(device ?? const Locale('fr'))),
            routerConfig: _router,
            builder: (context, child) => _LanguageSync(child: child!),
          ),
        ),
      ),
    );
  }
}

/// Keeps the account's language (used for SMS and WhatsApp messages) in step
/// with the app's. The device choice wins: it is the most recent one.
/// Before onboarding is done, onboarding itself sends the language.
class _LanguageSync extends StatelessWidget {
  const _LanguageSync({required this.child});

  final Widget child;

  static Future<void> _sync(BuildContext context) async {
    final language = context.read<LanguageCubit>().state;
    final user = context.read<AuthBloc>().state.user;
    if (language == null || user == null || !user.onboarded || user.language == language) return;
    final auth = context.read<AuthBloc>();
    try {
      auth.add(AuthUserChanged(await context.read<AuthApi>().updateProfile(language: language)));
    } on Object {
      // Offline: tried again on the next change or launch.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<LanguageCubit, String?>(listener: (context, _) => _sync(context)),
        BlocListener<AuthBloc, AuthState>(
          listenWhen: (a, b) => b.user != null && a.user?.language != b.user?.language || a.user?.onboarded != b.user?.onboarded,
          listener: (context, _) => _sync(context),
        ),
        // One user's events never show to the next one on this device.
        BlocListener<AuthBloc, AuthState>(
          listenWhen: (a, b) => a.user?.id != b.user?.id,
          listener: (context, _) {
            context.read<EventsCubit>().reset();
            context.read<ParticipationsCubit>().reset();
            context.read<DiscoverCubit>().reset();
          },
        ),
      ],
      child: child,
    );
  }
}
