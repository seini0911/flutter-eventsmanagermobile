import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/events_api.dart';
import '../../app/router.dart';
import '../../app/aurora.dart';
import '../../design/design.dart';
import '../discover/look.dart';
import '../../l10n/gen/app_localizations.dart';
import 'events_cubit.dart';
import 'format.dart';
import 'participations_cubit.dart';

/// The Events tab: the events I organise, and those I attend.
class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    context.read<EventsCubit>().load();
    context.read<ParticipationsCubit>().load();
  }

  Future<void> _refresh() => Future.wait([context.read<EventsCubit>().load(), context.read<ParticipationsCubit>().load()]);

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final state = context.watch<EventsCubit>().state;
    final attending = context.watch<ParticipationsCubit>().state;
    final hasEvents = state.status == LoadStatus.ready && state.events.isNotEmpty;
    final soon = DateTime.now().subtract(const Duration(days: 1));
    final upcoming = state.events.where((e) => !e.cancelled && (e.startsAt?.isAfter(soon) ?? false)).length;
    final guests = state.events.fold(0, (n, e) => n + e.stats.guests);
    final confirmed = state.events.fold(0, (n, e) => n + e.stats.attendingPlaces);
    return Scaffold(
      // Scaffold animates the button in when the first event appears.
      floatingActionButton: _tab == 0 && hasEvents
          ? FloatingActionButton.extended(
              onPressed: () => context.push(Routes.newEvent),
              icon: const Icon(Icons.add_rounded),
              label: Text(t.eventsNew),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: AuroraHeader(
                eyebrow: t.eventsEyebrow,
                title: t.eventsTitle,
                subtitle: t.eventsSubtitle,
                trailing: GlassIconButton(icon: Icons.travel_explore_rounded, tooltip: t.discoverTitle, onPressed: () => context.go(Routes.discover)),
                bottom: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GlassStat(value: '$upcoming', label: t.eventsStatUpcoming),
                        ),
                        const SizedBox(width: JosentTokens.spaceSm),
                        Expanded(
                          child: GlassStat(value: '$guests', label: t.eventsStatGuests),
                        ),
                        const SizedBox(width: JosentTokens.spaceSm),
                        Expanded(
                          child: GlassStat(value: '$confirmed', label: t.eventsStatConfirmed, accent: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: JosentTokens.spaceLg),
                    GlassSegmented(
                      labels: [t.eventsTabOrganising, t.eventsTabAttending],
                      selected: _tab,
                      onSelected: (i) => setState(() => _tab = i),
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: JosentTokens.spaceLg)),
            if (_tab == 0) ..._organising(context, state) else ..._attending(context, attending),
          ],
        ),
      ),
    );
  }

  List<Widget> _organising(BuildContext context, EventsState state) {
    final t = L10n.of(context);
    return switch (state.status) {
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
    };
  }

  List<Widget> _attending(BuildContext context, ParticipationsState state) {
    final t = L10n.of(context);
    return switch (state.status) {
      LoadStatus.loading => [
        SliverList.list(children: [for (var i = 0; i < 2; i++) const _CardSkeleton()]),
      ],
      LoadStatus.failed => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: EmptyState(
              icon: Icons.cloud_off_rounded,
              title: t.eventsLoadError,
              message: state.error == null ? null : eventsErrorText(t, state.error!),
              action: JosentButton(label: t.retry, icon: Icons.refresh_rounded, onPressed: context.read<ParticipationsCubit>().load),
            ),
          ),
        ),
      ],
      LoadStatus.ready when state.items.isEmpty => [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: RiseIn(
              child: EmptyState(
                icon: Icons.confirmation_number_outlined,
                title: t.attendingEmptyTitle,
                message: t.attendingEmptyBody,
                action: JosentButton(label: t.profileDiscover, icon: Icons.travel_explore_rounded, onPressed: () => context.go(Routes.discover)),
              ),
            ),
          ),
        ),
      ],
      LoadStatus.ready => [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, 0, JosentTokens.spaceLg, 32),
          sliver: SliverList.builder(
            itemCount: state.items.length,
            itemBuilder: (context, i) => RiseIn(
              key: ValueKey(state.items[i].inviteCode),
              delay: Duration(milliseconds: 50 * (i < 6 ? i : 6)),
              child: ParticipationCard(item: state.items[i]),
            ),
          ),
        ),
      ],
    };
  }
}

/// An event I attend: its kind, title, host and my reply.
class ParticipationCard extends StatelessWidget {
  const ParticipationCard({super.key, required this.item});

  final Participation item;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = item.startsAt;
    return JosentCard(
      onTap: () => context.push(item.isPublic ? Routes.attendingEvent(item.eventId) : Routes.invitation(item.inviteCode)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 58,
            height: 64,
            child: TypeCover(type: item.type, height: 64, radius: JosentTokens.radiusLg, iconSize: 24),
          ),
          const SizedBox(width: JosentTokens.spaceLg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: JosentTokens.spaceSm,
                  runSpacing: JosentTokens.spaceXs,
                  children: [
                    StatusPill(item.isPublic ? t.badgePublic : t.badgeInvitation, tone: PillTone.primary),
                    StatusPill(
                      item.cancelled ? t.eventCancelled : rsvpLabel(t, item.rsvp),
                      tone: item.cancelled
                          ? PillTone.danger
                          : switch (item.rsvp) {
                              RsvpStatus.attending => PillTone.success,
                              RsvpStatus.declined => PillTone.danger,
                              RsvpStatus.pending => PillTone.warning,
                            },
                    ),
                  ],
                ),
                const SizedBox(height: JosentTokens.spaceSm),
                Text(item.title, style: context.text.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  [if (start != null) shortWhen(start, locale), t.byHost(item.host), if (item.city != null) item.city!.name].join(' · '),
                  style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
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
                    if (event.isPublic) StatusPill([t.badgePublic, if (event.city != null) event.city!.name].join(' · '), tone: PillTone.success),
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
