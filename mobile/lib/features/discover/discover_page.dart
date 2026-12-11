import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/events_api.dart';
import '../../app/aurora.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../events/events_cubit.dart' show LoadStatus;
import '../events/format.dart';
import 'discover_cubit.dart';
import 'location.dart';
import 'look.dart';

/// Public events around the user, with search and a filter by kind.
class DiscoverPage extends StatefulWidget {
  const DiscoverPage({super.key});

  @override
  State<DiscoverPage> createState() => _DiscoverPageState();
}

class _DiscoverPageState extends State<DiscoverPage> {
  late final TextEditingController _search = TextEditingController(text: context.read<DiscoverCubit>().state.query);
  Timer? _debounce;

  String get _profileCity => context.read<AuthBloc>().state.user?.city ?? '';

  @override
  void initState() {
    super.initState();
    context.read<DiscoverCubit>().load(profileCity: _profileCity);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => context.read<DiscoverCubit>().search(q));
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final cubit = context.read<DiscoverCubit>();
    final s = context.watch<DiscoverCubit>().state;
    final origin = switch (s.origin) {
      Origin.device => t.discoverFromDevice,
      Origin.city => t.discoverFromCity(s.cityName),
      Origin.none => t.discoverEverywhere,
    };
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => cubit.load(profileCity: _profileCity),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: AuroraHeader(
                leading: Navigator.of(context).canPop()
                    ? GlassIconButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                        onPressed: context.pop,
                      )
                    : null,
                eyebrow: t.discoverEyebrow,
                title: t.discoverTitle,
                subtitle: origin,
                bottom: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GlassSearch(controller: _search, hint: t.discoverSearchHint, onChanged: _onSearch, onSubmitted: cubit.search),
                    if (s.origin != Origin.device && s.issue != null) ...[
                      const SizedBox(height: JosentTokens.spaceMd),
                      _LocationHint(
                        issue: s.issue!,
                        onUse: () => cubit.locate(profileCity: _profileCity),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 64,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, JosentTokens.spaceLg, JosentTokens.spaceLg, 0),
                  children: [
                    for (final type in <EventType?>[null, ...EventType.values])
                      Padding(
                        padding: const EdgeInsets.only(right: JosentTokens.spaceSm),
                        child: ChoiceChip(
                          avatar: type == null ? null : Icon(typeIcon(type), size: 16),
                          label: Text(type == null ? t.discoverAllTypes : typeLabel(t, type)),
                          selected: s.type == type,
                          onSelected: (_) => cubit.filter(type),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            ...switch (s.status) {
              LoadStatus.loading => [
                SliverList.list(children: [for (var i = 0; i < 3; i++) const _CardSkeleton()]),
              ],
              LoadStatus.failed => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: EmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: t.discoverLoadError,
                      message: s.error == null ? null : eventsErrorText(t, s.error!),
                      action: JosentButton(
                        label: t.retry,
                        icon: Icons.refresh_rounded,
                        onPressed: () => cubit.load(profileCity: _profileCity),
                      ),
                    ),
                  ),
                ),
              ],
              LoadStatus.ready when s.events.isEmpty => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: RiseIn(
                      child: EmptyState(
                        icon: Icons.travel_explore_rounded,
                        title: t.discoverEmptyTitle,
                        message: t.discoverEmptyBody,
                        action: JosentButton(label: t.eventsNew, icon: Icons.add_rounded, onPressed: () => context.go(Routes.newEvent)),
                      ),
                    ),
                  ),
                ),
              ],
              LoadStatus.ready => [
                if (s.near.isNotEmpty) ..._section(context, s.origin == Origin.none ? null : t.discoverNear, s.near),
                if (s.elsewhere.isNotEmpty) ..._section(context, t.discoverElsewhere, s.elsewhere),
                const SliverToBoxAdapter(child: SizedBox(height: JosentTokens.space2xl)),
              ],
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _section(BuildContext context, String? title, List<PublicEvent> events) => [
    if (title != null)
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceLg, JosentTokens.spaceXl, JosentTokens.spaceSm),
        sliver: SliverToBoxAdapter(
          child: Semantics(header: true, container: true, child: Text(title, style: context.text.titleLarge)),
        ),
      ),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
      sliver: SliverList.builder(
        itemCount: events.length,
        itemBuilder: (context, i) => RiseIn(
          key: ValueKey(events[i].id),
          delay: Duration(milliseconds: 50 * (i < 6 ? i : 6)),
          child: Padding(
            padding: const EdgeInsets.only(bottom: JosentTokens.spaceSm),
            child: PublicEventCard(
              event: events[i],
              onTap: () => context.push(Routes.discoverEvent(events[i].id), extra: events[i]),
            ),
          ),
        ),
      ),
    ),
  ];
}

/// A public event: a colourful cover with its date, then title, place and attendance.
class PublicEventCard extends StatelessWidget {
  const PublicEventCard({super.key, required this.event, required this.onTap, this.compact = false});

  final PublicEvent event;
  final VoidCallback onTap;

  /// For horizontal carousels.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = event.startsAt;
    final place = event.parts.isEmpty ? '' : event.parts.first.place;
    return JosentCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Hero(
            tag: 'cover-${event.id}',
            child: TypeCover(
              type: event.type,
              height: compact ? 96 : 120,
              radius: 0,
              child: Positioned(
                left: 12,
                top: 12,
                child: GlassPanel(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  radius: 12,
                  child: Text(
                    start == null ? '' : shortWhen(start, locale).toUpperCase(),
                    style: josentStyle(size: 11, weight: FontWeight.w800, letterSpacing: 0.6, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, JosentTokens.spaceMd, JosentTokens.spaceLg, JosentTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, style: context.text.titleMedium, maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.place_rounded, size: 15, color: context.colors.primary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        [
                          if (place.isNotEmpty && !compact) place,
                          event.city.name,
                          distanceText(t, event.distanceKm),
                        ].where((x) => x.isNotEmpty).join(' · '),
                        style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: JosentTokens.spaceSm),
                Row(
                  children: [
                    Icon(Icons.groups_rounded, size: 16, color: context.josent.inkMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        t.goingCount(event.going),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelMedium?.copyWith(color: context.josent.inkMuted),
                      ),
                    ),
                    if (event.spotsLeft != null) StatusPill(t.spotsLeft(event.spotsLeft!), tone: event.full ? PillTone.danger : PillTone.warning),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassSearch extends StatelessWidget {
  const _GlassSearch({required this.controller, required this.hint, required this.onChanged, required this.onSubmitted});

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  @override
  Widget build(BuildContext context) {
    final white = Colors.white.withValues(alpha: 0.8);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      radius: 18,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        cursorColor: Colors.white,
        style: josentStyle(size: 15, color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: josentStyle(size: 15, color: white),
          prefixIcon: Icon(Icons.search_rounded, color: white),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }
}

class _LocationHint extends StatelessWidget {
  const _LocationHint({required this.issue, required this.onUse});

  final LocationIssue issue;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final forever = issue == LocationIssue.deniedForever;
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      radius: 18,
      child: Row(
        children: [
          const Icon(Icons.my_location_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              forever ? t.discoverLocationDenied : t.discoverLocationOff,
              style: josentStyle(size: 12.5, height: 1.35, color: Colors.white.withValues(alpha: 0.9)),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: goldOnDark),
            onPressed: forever ? () => context.read<DiscoverCubit>().location.openSettings() : onUse,
            child: Text(forever ? t.discoverOpenSettings : t.discoverUseLocation),
          ),
        ],
      ),
    );
  }
}

/// Gold that reads well on the violet backdrop.
const goldOnDark = Color(0xFFFFC46B);

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg, vertical: JosentTokens.spaceXs),
    child: Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Skeleton(height: 120, radius: 0),
          Padding(
            padding: EdgeInsets.all(JosentTokens.spaceLg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(height: 20),
                SizedBox(height: JosentTokens.spaceSm),
                Skeleton(width: 160, height: 12),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
