import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/events_api.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import 'events_cubit.dart';
import 'format.dart';

/// The Events tab: the organiser's events, soonest first.
class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  @override
  void initState() {
    super.initState();
    context.read<EventsCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final state = context.watch<EventsCubit>().state;
    final hasEvents = state.status == LoadStatus.ready && state.events.isNotEmpty;
    return Scaffold(
      // Scaffold animates the button in when the first event appears.
      floatingActionButton: hasEvents
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.newEvent),
              icon: const Icon(Icons.add_rounded),
              label: Text(t.eventsNew),
            )
          : null,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: context.read<EventsCubit>().load,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceXl, JosentTokens.spaceXl, JosentTokens.spaceLg),
                sliver: SliverToBoxAdapter(
                  child: Semantics(header: true, container: true, child: Text(t.eventsTitle, style: context.text.headlineMedium)),
                ),
              ),
              ...switch (state.status) {
                LoadStatus.loading => [
                  SliverList.list(children: [for (var i = 0; i < 3; i++) const _CardSkeleton()]),
                ],
                LoadStatus.failed => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: EmptyState(
                        icon: Icons.cloud_off_rounded,
                        title: t.eventsLoadError,
                        message: state.error == null ? null : eventsErrorText(t, state.error!),
                        action: JosentButton(label: t.retry, icon: Icons.refresh_rounded, onPressed: context.read<EventsCubit>().load),
                      ),
                    ),
                  ),
                ],
                LoadStatus.ready when state.events.isEmpty => [
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: RiseIn(
                        child: EmptyState(
                          icon: Icons.celebration_outlined,
                          title: t.eventsEmptyTitle,
                          message: t.eventsEmptyBody,
                          action: JosentButton(label: t.eventsNew, icon: Icons.add_rounded, onPressed: () => context.push(Routes.newEvent)),
                        ),
                      ),
                    ),
                  ),
                ],
                LoadStatus.ready => [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, 0, JosentTokens.spaceLg, 96),
                    sliver: SliverList.builder(
                      itemCount: state.events.length,
                      itemBuilder: (context, i) => RiseIn(
                        key: ValueKey(state.events[i].id),
                        delay: Duration(milliseconds: 50 * (i < 6 ? i : 6)),
                        child: EventCard(event: state.events[i]),
                      ),
                    ),
                  ),
                ],
              },
            ],
          ),
        ),
      ),
    );
  }
}

/// An event in the list: its date, title, first place and reply progress.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = event.startsAt;
    final s = event.stats;
    return JosentCard(
      onTap: () => context.push(Routes.event(event.id), extra: event),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DateBadge(date: start, locale: locale, muted: event.cancelled),
          const SizedBox(width: JosentTokens.spaceLg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: JosentTokens.spaceSm,
                  runSpacing: JosentTokens.spaceXs,
                  children: [
                    StatusPill(typeLabel(t, event.type), tone: PillTone.primary),
                    if (event.cancelled) StatusPill(t.eventCancelled, tone: PillTone.danger),
                  ],
                ),
                const SizedBox(height: JosentTokens.spaceSm),
                Text(event.title, style: context.text.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (start != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    [shortWhen(start, locale), if (event.parts.first.place.isNotEmpty) event.parts.first.place].join(' · '),
                    style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: JosentTokens.spaceMd),
                ClipRRect(
                  borderRadius: BorderRadius.circular(JosentTokens.radiusPill),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: s.replyRate),
                    duration: JosentMotion.slow(context),
                    curve: JosentTokens.ease,
                    builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 6, backgroundColor: context.colors.surfaceContainerHigh),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${t.eventGuestCount(s.guests)} · ${t.eventAttendingCount(s.attending)}',
                  style: context.text.labelSmall?.copyWith(color: context.josent.inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DateBadge extends StatelessWidget {
  const _DateBadge({required this.date, required this.locale, this.muted = false});

  final DateTime? date;
  final String locale;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final d = date;
    return Container(
      width: 58,
      padding: const EdgeInsets.symmetric(vertical: JosentTokens.spaceSm),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(JosentTokens.radiusLg),
        gradient: muted
            ? null
            : const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7B4BD6), Color(0xFF4A2A8F)]),
        color: muted ? context.colors.surfaceContainerHigh : null,
      ),
      child: Column(
        children: [
          Text(
            d == null ? '–' : '${d.day}',
            style: josentStyle(size: 22, weight: FontWeight.w800, display: true, color: muted ? context.josent.inkMuted : Colors.white),
          ),
          if (d != null)
            Text(
              monthShort(d, locale).toUpperCase(),
              style: josentStyle(size: 11, weight: FontWeight.w700, color: muted ? context.josent.inkMuted : Colors.white.withValues(alpha: 0.85)),
            ),
        ],
      ),
    );
  }
}

class _CardSkeleton extends StatelessWidget {
  const _CardSkeleton();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg, vertical: JosentTokens.spaceXs),
    child: Card(
      child: Padding(
        padding: EdgeInsets.all(JosentTokens.spaceLg),
        child: Row(
          children: [
            Skeleton(width: 58, height: 58, radius: JosentTokens.radiusLg),
            SizedBox(width: JosentTokens.spaceLg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Skeleton(width: 80, height: 18),
                  SizedBox(height: JosentTokens.spaceSm),
                  Skeleton(height: 20),
                  SizedBox(height: JosentTokens.spaceSm),
                  Skeleton(width: 160, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
