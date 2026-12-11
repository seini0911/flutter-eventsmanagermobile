import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';
import '../../app/aurora.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../events/events_cubit.dart' show LoadStatus;
import '../events/format.dart';
import '../events/participations_cubit.dart';
import 'look.dart';

/// One public event: what, when, where, who is coming, and "I'm going".
class PublicEventPage extends StatefulWidget {
  const PublicEventPage({super.key, required this.id, this.initial});

  final String id;

  /// The event as the list knew it, shown at once while the latest loads.
  final PublicEvent? initial;

  @override
  State<PublicEventPage> createState() => _PublicEventPageState();
}

class _PublicEventPageState extends State<PublicEventPage> {
  late PublicEvent? _event = widget.initial;
  ApiException? _loadError;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    final p = context.read<ParticipationsCubit>();
    if (p.state.status != LoadStatus.ready) p.load();
  }

  Future<void> _load() async {
    try {
      final e = await context.read<EventsApi>().publicEvent(widget.id);
      if (mounted) {
        setState(() {
          _event = e.distanceKm == null ? e.withDistance(_event?.distanceKm) : e;
          _loadError = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
  }

  String _error(L10n t, ApiException e) => e.code == 'event_full' ? t.eventFull : eventsErrorText(t, e);

  Future<void> _join(int current) async {
    final e = _event!;
    final max = (e.spotsLeft == null ? 10 : (e.spotsLeft! + current)).clamp(1, 10);
    final places = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => _PlacesSheet(initial: current == 0 ? 1 : current.clamp(1, max), max: max),
    );
    if (places == null || !mounted) return;
    await _act(() => context.read<EventsApi>().join(widget.id, places: places));
  }

  Future<void> _leave() => _act(() => context.read<EventsApi>().leave(widget.id));

  /// Joins or leaves. Success shows in the bar itself (no message over it); errors are told.
  Future<void> _act(Future<Attendance> Function() call) async {
    final t = L10n.of(context);
    final participations = context.read<ParticipationsCubit>();
    setState(() => _busy = true);
    try {
      await call();
      await Future.wait([participations.load(), _load()]);
      if (mounted) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } on ApiException catch (e) {
      _toast(_error(t, e));
      await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final e = _event;
    if (e == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : EmptyState(
                  icon: Icons.event_busy_rounded,
                  title: _loadError!.code == 'not_found' || _loadError!.status == 404 ? t.discoverEmptyTitle : t.discoverLoadError,
                  action: JosentButton(label: t.retry, icon: Icons.refresh_rounded, onPressed: _load),
                ),
        ),
      );
    }
    final mine = context.select((ParticipationsCubit c) => c.state.forEvent(widget.id));
    final going = mine != null && mine.rsvp == RsvpStatus.attending;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = e.startsAt;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Hero(event: e)),
          SliverPadding(
            padding: const EdgeInsets.all(JosentTokens.spaceXl),
            sliver: SliverList.list(
              children: [
                if (e.cancelled) ...[RiseIn(child: _Banner(text: t.eventCancelledBanner)), const SizedBox(height: JosentTokens.spaceLg)],
                RiseIn(
                  child: JosentCard(
                    child: Column(
                      children: [
                        if (start != null) _InfoRow(icon: Icons.calendar_month_rounded, title: longDay(start, locale), subtitle: time(start, locale)),
                        _InfoRow(
                          icon: Icons.place_rounded,
                          title: e.parts.isEmpty || e.parts.first.place.isEmpty ? e.city.name : e.parts.first.place,
                          subtitle: [
                            if (e.parts.isNotEmpty && e.parts.first.place.isNotEmpty) e.city.name,
                            distanceText(t, e.distanceKm),
                          ].where((x) => x.isNotEmpty).join(' · '),
                        ),
                        _InfoRow(icon: Icons.person_rounded, title: t.byHost(e.host)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: JosentTokens.spaceLg),
                RiseIn(
                  delay: const Duration(milliseconds: 60),
                  child: _Attendance(event: e),
                ),
                if (e.message.isNotEmpty) ...[
                  const SizedBox(height: JosentTokens.spaceXl),
                  Semantics(header: true, container: true, child: Text(t.eventAbout, style: context.text.titleLarge)),
                  const SizedBox(height: JosentTokens.spaceSm),
                  Text(e.message, style: context.text.bodyLarge?.copyWith(height: 1.5)),
                ],
                if (e.parts.length > 1) ...[
                  const SizedBox(height: JosentTokens.spaceXl),
                  Semantics(header: true, container: true, child: Text(t.eventProgramme, style: context.text.titleLarge)),
                  const SizedBox(height: JosentTokens.spaceSm),
                  for (final p in e.parts)
                    Semantics(
                      container: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: JosentTokens.spaceSm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 64,
                              child: Text(
                                time(p.startsAt, locale),
                                style: josentStyle(size: 17, weight: FontWeight.w800, display: true, color: context.colors.primary),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(p.name, style: context.text.titleMedium),
                                  Text(
                                    [longDay(p.startsAt, locale), if (p.place.isNotEmpty) p.place].join(' · '),
                                    style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 96),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: e.cancelled
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceSm, JosentTokens.spaceXl, JosentTokens.spaceMd),
                child: AnimatedSwitcher(
                  duration: JosentMotion.base(context),
                  child: going
                      ? _Going(
                          key: const ValueKey('going'),
                          places: mine.rsvpPlaces,
                          busy: _busy,
                          onChange: () => _join(mine.rsvpPlaces),
                          onLeave: _leave,
                        )
                      : JosentButton(
                          key: const ValueKey('join'),
                          label: e.full ? t.spotsLeft(0) : t.joinCta,
                          icon: Icons.celebration_rounded,
                          expand: true,
                          loading: _busy,
                          onPressed: e.full ? null : () => _join(0),
                        ),
                ),
              ),
            ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.event});

  final PublicEvent event;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    return Stack(
      children: [
        Hero(
          tag: 'cover-${event.id}',
          child: TypeCover(type: event.type, height: 300, radius: 0, iconSize: 72),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black.withValues(alpha: 0.25), Colors.transparent, Colors.black.withValues(alpha: 0.45)],
              ),
            ),
          ),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.all(JosentTokens.spaceLg),
            child: SizedBox(
              height: 300 - 2 * JosentTokens.spaceLg - MediaQuery.paddingOf(context).top,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                    onPressed: context.pop,
                  ),
                  const Spacer(),
                  RiseIn(child: Eyebrow(typeLabel(t, event.type))),
                  const SizedBox(height: JosentTokens.spaceSm),
                  RiseIn(
                    delay: const Duration(milliseconds: 60),
                    child: Semantics(
                      header: true,
                      container: true,
                      child: Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: josentStyle(size: 28, weight: FontWeight.w800, display: true, height: 1.1, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.title, this.subtitle = ''});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: context.colors.primaryFixed, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, size: 20, color: context.colors.primary),
            ),
            const SizedBox(width: JosentTokens.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: context.text.titleSmall),
                  if (subtitle.isNotEmpty) Text(subtitle, style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Attendance extends StatelessWidget {
  const _Attendance({required this.event});

  final PublicEvent event;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final cap = event.capacity;
    return JosentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.groups_rounded, color: context.colors.primary),
              const SizedBox(width: JosentTokens.spaceSm),
              Expanded(child: Text(t.goingCount(event.going), style: context.text.titleMedium)),
              if (event.spotsLeft != null) StatusPill(t.spotsLeft(event.spotsLeft!), tone: event.full ? PillTone.danger : PillTone.warning),
            ],
          ),
          if (cap != null) ...[
            const SizedBox(height: JosentTokens.spaceMd),
            ClipRRect(
              borderRadius: BorderRadius.circular(JosentTokens.radiusPill),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (event.going / cap).clamp(0, 1)),
                duration: JosentMotion.slow(context),
                curve: JosentTokens.ease,
                builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: context.colors.surfaceContainerHigh),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Going extends StatelessWidget {
  const _Going({super.key, required this.places, required this.busy, required this.onChange, required this.onLeave});

  final int places;
  final bool busy;
  final VoidCallback onChange;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final white = OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
      minimumSize: const Size(0, 40),
    );
    return Container(
      padding: const EdgeInsets.all(JosentTokens.spaceMd),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(colors: [Color(0xFF2D1B55), Color(0xFF7B4FD6)]),
        boxShadow: [BoxShadow(color: const Color(0xFF7B4FD6).withValues(alpha: 0.35), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.verified_rounded, color: Color(0xFFFFC46B)),
              const SizedBox(width: JosentTokens.spaceSm),
              Expanded(
                child: Semantics(
                  container: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: t.joinedTitle,
                          style: josentStyle(size: 15, weight: FontWeight.w800, color: Colors.white),
                        ),
                        TextSpan(
                          text: ' · ${t.joinedPlaces(places)}',
                          style: josentStyle(size: 13, color: Colors.white.withValues(alpha: 0.8)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (busy) const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
            ],
          ),
          const SizedBox(height: JosentTokens.spaceSm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(style: white, onPressed: busy ? null : onChange, child: Text(t.joinChange)),
              ),
              const SizedBox(width: JosentTokens.spaceSm),
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFFFC46B), minimumSize: const Size(0, 40)),
                  onPressed: busy ? null : onLeave,
                  child: Text(t.leaveCta),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(JosentTokens.spaceLg),
    decoration: BoxDecoration(color: context.josent.dangerFixed, borderRadius: BorderRadius.circular(JosentTokens.radiusLg)),
    child: Row(
      children: [
        Icon(Icons.event_busy_rounded, color: context.josent.danger),
        const SizedBox(width: JosentTokens.spaceMd),
        Expanded(
          child: Text(text, style: context.text.titleSmall?.copyWith(color: context.josent.danger)),
        ),
      ],
    ),
  );
}

/// "How many of you?" with − and + buttons.
class _PlacesSheet extends StatefulWidget {
  const _PlacesSheet({required this.initial, required this.max});

  final int initial;
  final int max;

  @override
  State<_PlacesSheet> createState() => _PlacesSheetState();
}

class _PlacesSheetState extends State<_PlacesSheet> {
  late int _n = widget.initial;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, 0, JosentTokens.spaceXl, JosentTokens.spaceXl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.joinTitle, style: context.text.titleLarge),
            const SizedBox(height: JosentTokens.spaceXl),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  iconSize: 28,
                  tooltip: t.decreasePlaces,
                  onPressed: _n > 1 ? () => setState(() => _n--) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 96,
                  child: AnimatedSwitcher(
                    duration: JosentMotion.fast(context),
                    transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
                    child: Text(
                      '$_n',
                      key: ValueKey(_n),
                      textAlign: TextAlign.center,
                      style: josentStyle(size: 44, weight: FontWeight.w800, display: true, color: context.colors.primary),
                    ),
                  ),
                ),
                IconButton.filledTonal(
                  iconSize: 28,
                  tooltip: t.increasePlaces,
                  onPressed: _n < widget.max ? () => setState(() => _n++) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            const SizedBox(height: JosentTokens.spaceSm),
            Text(t.placesCount(_n), style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted)),
            const SizedBox(height: JosentTokens.spaceXl),
            JosentButton(label: t.joinConfirm, icon: Icons.check_rounded, expand: true, onPressed: () => Navigator.pop(context, _n)),
          ],
        ),
      ),
    );
  }
}
