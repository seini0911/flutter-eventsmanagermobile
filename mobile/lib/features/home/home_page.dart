import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../app/brand.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../discover/discover_cubit.dart';
import '../discover/discover_page.dart';
import '../events/events_cubit.dart' show LoadStatus;
import '../onboarding/onboarding_page.dart' show initialsOf;

/// Screen 1.5, the organiser's home. Events are not built yet, so the hero
/// invites to create the first one and the to-do list is empty.
class HomePage extends StatelessWidget {
  const HomePage({super.key, this.now});

  /// For tests: the time used for the greeting.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final user = context.select((AuthBloc b) => b.state.user);
    final hour = (now ?? DateTime.now)().hour;
    final name = user?.firstName ?? '';
    final greeting = hour >= 4 && hour < 18 ? t.greetingMorning(name) : t.greetingEvening(name);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
              child: BrandBackdrop(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceLg, JosentTokens.spaceXl, JosentTokens.spaceXl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        RiseIn(
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.white.withValues(alpha: 0.15),
                                  border: Border.all(color: goldAccent, width: 2),
                                ),
                                child: initialsOf(user?.name ?? '').isEmpty
                                    ? const Icon(Icons.person_rounded, color: Colors.white)
                                    : Text(initialsOf(user!.name),
                                        style: josentStyle(size: 18, weight: FontWeight.w800, display: true, color: Colors.white)),
                              ),
                              const SizedBox(width: JosentTokens.spaceMd),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${greeting.trim()} 👋',
                                        style: josentStyle(size: 22, weight: FontWeight.w800, display: true, color: Colors.white)),
                                    if (user != null && user.city.isNotEmpty)
                                      Row(children: [
                                        Icon(Icons.place_outlined, size: 15, color: Colors.white.withValues(alpha: 0.8)),
                                        const SizedBox(width: 4),
                                        Text(user.city, style: josentStyle(size: 13, color: Colors.white.withValues(alpha: 0.8))),
                                      ]),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: JosentTokens.spaceXl),
                        RiseIn(
                          delay: const Duration(milliseconds: 80),
                          child: Container(
                            padding: const EdgeInsets.all(JosentTokens.spaceXl),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(t.homeNoEventTitle.toUpperCase(),
                                    style: josentStyle(size: 11, weight: FontWeight.w700, letterSpacing: 1.4, color: goldAccent)),
                                const SizedBox(height: JosentTokens.spaceSm),
                                Text(t.homeNoEventBody, style: josentStyle(size: 15, height: 1.45, color: Colors.white)),
                                const SizedBox(height: JosentTokens.spaceLg),
                                SizedBox(
                                  width: double.infinity,
                                  child: PressableScale(
                                    onTap: () => context.go(Routes.events),
                                    child: FilledButton.icon(
                                      onPressed: () => context.go(Routes.events),
                                      style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: violet),
                                      icon: const Icon(Icons.add_rounded),
                                      label: Text(t.homeCreateEvent),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(JosentTokens.spaceXl),
            sliver: SliverList.list(
              children: [
                RiseIn(delay: const Duration(milliseconds: 140), child: Text(t.quickActions, style: context.text.titleLarge)),
                const SizedBox(height: JosentTokens.spaceLg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, (icon, label, color, route)) in [
                      (Icons.brush_rounded, t.quickDesign, const Color(0xFFEDE5FF), Routes.studio),
                      (Icons.add_rounded, t.quickNewEvent, const Color(0xFFFFE2BF), Routes.events),
                      (Icons.apartment_rounded, t.quickFindHall, const Color(0xFFC9F5E7), Routes.venues),
                      (Icons.storefront_rounded, t.quickProviders, const Color(0xFFFFDDE2), Routes.venues),
                    ].indexed)
                      Expanded(
                        child: RiseIn(
                          delay: Duration(milliseconds: 180 + 60 * i),
                          child: _QuickAction(icon: icon, label: label, color: color, onTap: () => context.go(route)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: JosentTokens.space2xl),
                const RiseIn(delay: Duration(milliseconds: 380), child: _NearYou()),
                const SizedBox(height: JosentTokens.space2xl),
                RiseIn(delay: const Duration(milliseconds: 420), child: Text(t.todoTitle, style: context.text.titleLarge)),
                const SizedBox(height: JosentTokens.spaceMd),
                RiseIn(
                  delay: const Duration(milliseconds: 470),
                  child: JosentCard(
                    child: Row(
                      children: [
                        Icon(Icons.task_alt_rounded, color: context.josent.success),
                        const SizedBox(width: JosentTokens.spaceMd),
                        Expanded(child: Text(t.todoEmpty, style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.color, required this.onTap});

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(JosentTokens.radiusLg)),
              child: Icon(icon, color: aubergine),
            ),
            const SizedBox(height: JosentTokens.spaceSm),
            Text(label, textAlign: TextAlign.center, style: context.text.labelMedium),
          ],
        ),
      ),
    );
  }
}

/// "Près de vous": a few public events around the user, and a way to see all.
class _NearYou extends StatefulWidget {
  const _NearYou();

  @override
  State<_NearYou> createState() => _NearYouState();
}

class _NearYouState extends State<_NearYou> {
  @override
  void initState() {
    super.initState();
    context.read<DiscoverCubit>().load(profileCity: context.read<AuthBloc>().state.user?.city ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final s = context.watch<DiscoverCubit>().state;
    final events = s.events.take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Semantics(header: true, container: true, child: Text(t.discoverNear, style: context.text.titleLarge))),
            TextButton.icon(
              onPressed: () => context.push(Routes.discover),
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: Text(events.isEmpty ? t.homeDiscover : t.seeAll),
            ),
          ],
        ),
        const SizedBox(height: JosentTokens.spaceSm),
        if (s.status != LoadStatus.loading && events.isEmpty)
          JosentCard(
            onTap: () => context.push(Routes.discover),
            child: Row(
              children: [
                Icon(Icons.radar_rounded, color: context.colors.primary),
                const SizedBox(width: JosentTokens.spaceMd),
                Expanded(child: Text(t.homeNearEmpty, style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted))),
              ],
            ),
          )
        else
          SizedBox(
            height: 232,
            child: s.status == LoadStatus.loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: events.length,
                    separatorBuilder: (_, _) => const SizedBox(width: JosentTokens.spaceMd),
                    itemBuilder: (context, i) => SizedBox(
                      width: 250,
                      child: PublicEventCard(
                        event: events[i],
                        compact: true,
                        onTap: () => context.push(Routes.discoverEvent(events[i].id), extra: events[i]),
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}
