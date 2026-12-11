import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/aurora.dart';
import '../../app/brand.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../auth/phone.dart';
import '../events/events_cubit.dart';
import '../events/participations_cubit.dart';
import '../onboarding/onboarding_page.dart' show initialsOf;
import '../settings/language_cubit.dart';

/// Profile tab: who is signed in, their activity, preferences and signing out.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    // The counts in the header.
    if (context.read<EventsCubit>().state.status != LoadStatus.ready) context.read<EventsCubit>().load();
    if (context.read<ParticipationsCubit>().state.status != LoadStatus.ready) context.read<ParticipationsCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final user = context.select((AuthBloc b) => b.state.user);
    final language = context.watch<LanguageCubit>().state ?? 'fr';
    final organised = context.select((EventsCubit c) => c.state.events.length);
    final attending = context.select((ParticipationsCubit c) => c.state.items.length);
    if (user == null) return const SizedBox.shrink();
    return Scaffold(
      // A short page: built whole, so every row is reachable without lazy building.
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              child: BrandBackdrop(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceMd, JosentTokens.spaceXl, JosentTokens.spaceXl),
                    child: Column(
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: RiseIn(child: Eyebrow(t.profileEyebrow)),
                        ),
                        const SizedBox(height: JosentTokens.spaceLg),
                        RiseIn(
                          delay: const Duration(milliseconds: 60),
                          child: RingAvatar(initials: initialsOf(user.name), size: 104),
                        ),
                        const SizedBox(height: JosentTokens.spaceLg),
                        RiseIn(
                          delay: const Duration(milliseconds: 100),
                          child: Semantics(
                            header: true,
                            container: true,
                            child: Text(
                              user.name.isEmpty ? t.profileNoName : user.name,
                              textAlign: TextAlign.center,
                              style: josentStyle(size: 26, weight: FontWeight.w800, display: true, color: Colors.white),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        RiseIn(
                          delay: const Duration(milliseconds: 130),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: JosentTokens.spaceMd,
                            children: [
                              _Meta(icon: Icons.phone_iphone_rounded, text: CmPhone.display(user.phone)),
                              if (user.city.isNotEmpty) _Meta(icon: Icons.place_rounded, text: user.city),
                            ],
                          ),
                        ),
                        const SizedBox(height: JosentTokens.spaceXl),
                        RiseIn(
                          delay: const Duration(milliseconds: 170),
                          child: Row(
                            children: [
                              Expanded(
                                child: GlassStat(value: '$organised', label: t.profileStatOrganised),
                              ),
                              const SizedBox(width: JosentTokens.spaceSm),
                              Expanded(
                                child: GlassStat(value: '$attending', label: t.profileStatAttending, accent: true),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(JosentTokens.spaceXl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Section(
                    delay: 200,
                    title: t.profileShortcuts,
                    children: [
                      _Tile(
                        icon: Icons.event_rounded,
                        color: const Color(0xFFEDE5FF),
                        title: t.profileMyEvents,
                        onTap: () => context.go(Routes.events),
                      ),
                      _Tile(
                        icon: Icons.travel_explore_rounded,
                        color: const Color(0xFFC9F5E7),
                        title: t.profileDiscover,
                        onTap: () => context.go(Routes.discover),
                      ),
                      _Tile(icon: Icons.add_rounded, color: const Color(0xFFFFE2BF), title: t.eventsNew, onTap: () => context.go(Routes.newEvent)),
                    ],
                  ),
                  _Section(
                    delay: 260,
                    title: t.profilePreferences,
                    children: [
                      _Tile(
                        icon: Icons.translate_rounded,
                        color: const Color(0xFFFFDDE2),
                        title: t.profileLanguage,
                        trailing: SegmentedButton<String>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 'fr', label: Text('FR'), tooltip: 'Français'),
                            ButtonSegment(value: 'en', label: Text('EN'), tooltip: 'English'),
                          ],
                          selected: {language},
                          onSelectionChanged: (s) => context.read<LanguageCubit>().choose(s.first),
                        ),
                      ),
                    ],
                  ),
                  _Section(
                    delay: 320,
                    title: t.profileAccount,
                    children: [
                      _Tile(
                        icon: Icons.logout_rounded,
                        color: context.josent.dangerFixed,
                        iconColor: context.josent.danger,
                        title: t.profileSignOut,
                        onTap: () => context.read<AuthBloc>().add(const AuthSignOutRequested()),
                      ),
                    ],
                  ),
                  const SizedBox(height: JosentTokens.spaceLg),
                  Center(
                    child: Text('JOSENT · Join, Share & Enjoy Events', style: context.text.labelSmall?.copyWith(color: context.josent.inkMuted)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 15, color: goldAccent),
      const SizedBox(width: 4),
      Text(
        text,
        style: josentStyle(size: 13.5, weight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
      ),
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children, required this.delay});

  final String title;
  final List<Widget> children;
  final int delay;

  @override
  Widget build(BuildContext context) {
    return RiseIn(
      delay: Duration(milliseconds: delay),
      child: Padding(
        padding: const EdgeInsets.only(bottom: JosentTokens.spaceXl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: JosentTokens.spaceSm),
              child: Semantics(
                header: true,
                container: true,
                child: Text(
                  title.toUpperCase(),
                  style: context.text.labelMedium?.copyWith(letterSpacing: 1.2, color: context.josent.inkMuted, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            JosentCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (i, c) in children.indexed) ...[if (i > 0) const Divider(height: 1, indent: 64), c],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.color, required this.title, this.onTap, this.trailing, this.iconColor});

  final IconData icon;
  final Color color;
  final Color? iconColor;
  final String title;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, size: 20, color: iconColor ?? aubergine),
      ),
      title: Text(title, style: context.text.titleSmall),
      trailing: trailing ?? (onTap == null ? null : Icon(Icons.chevron_right_rounded, color: context.josent.inkMuted)),
    );
  }
}
