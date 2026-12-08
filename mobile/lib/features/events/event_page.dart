import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/events_api.dart';
import '../../app/brand.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../onboarding/onboarding_page.dart' show initialsOf;
import 'event_cubit.dart';
import 'events_cubit.dart';
import 'format.dart';

/// Screen 3.4: one event, its reply counts, programme and guests.
class EventPage extends StatelessWidget {
  const EventPage({super.key, required this.id, this.initial});

  final String id;

  /// The event as the list knew it, shown at once while the latest loads.
  final Event? initial;

  @override
  Widget build(BuildContext context) {
    final list = context.read<EventsCubit>();
    return PopScope(
      // Guests may have replied while this page was open: the list refreshes on the way back.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) list.load();
      },
      child: BlocProvider(
        create: (context) => EventCubit(context.read<EventsApi>(), id, initial: initial, onChanged: list.upsert)..load(),
        child: const _EventView(),
      ),
    );
  }
}

void _toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}

class _EventView extends StatelessWidget {
  const _EventView();

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final s = context.watch<EventCubit>().state;
    final e = s.event;
    if (e == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: s.loading
              ? const CircularProgressIndicator()
              : EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: t.eventsLoadError,
                  message: s.error == null ? null : eventsErrorText(t, s.error!),
                  action: JosentButton(label: t.retry, onPressed: context.read<EventCubit>().load),
                ),
        ),
      );
    }
    return Scaffold(
      floatingActionButton: e.cancelled
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _addGuest(context),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: Text(t.eventAddGuest),
            ),
      body: RefreshIndicator(
        onRefresh: context.read<EventCubit>().load,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _Header(event: e)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, JosentTokens.spaceLg, JosentTokens.spaceLg, 0),
              sliver: SliverList.list(
                children: [
                  if (e.cancelled)
                    Container(
                      margin: const EdgeInsets.only(bottom: JosentTokens.spaceLg),
                      padding: const EdgeInsets.all(JosentTokens.spaceMd),
                      decoration: BoxDecoration(color: context.josent.dangerFixed, borderRadius: BorderRadius.circular(JosentTokens.radiusMd)),
                      child: Text(
                        t.eventCancelledBanner,
                        style: context.text.bodyMedium?.copyWith(color: context.josent.danger, fontWeight: FontWeight.w600),
                      ),
                    ),
                  RiseIn(child: _Stats(stats: e.stats)),
                  const SizedBox(height: JosentTokens.spaceXl),
                  RiseIn(
                    delay: const Duration(milliseconds: 80),
                    child: _Programme(parts: e.parts),
                  ),
                  const SizedBox(height: JosentTokens.spaceXl),
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(header: true, container: true, child: Text(t.eventGuests, style: context.text.titleLarge)),
                      ),
                      if (s.guests.isNotEmpty) StatusPill(t.eventGuestCount(s.guests.length)),
                    ],
                  ),
                  const SizedBox(height: JosentTokens.spaceSm),
                ],
              ),
            ),
            if (s.guests.isEmpty && !s.loading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
                  child: Text(t.eventGuestsEmpty, style: context.text.bodyMedium?.copyWith(color: context.josent.inkMuted)),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(JosentTokens.spaceSm, 0, JosentTokens.spaceSm, 120),
              sliver: SliverList.builder(
                itemCount: s.guests.length,
                itemBuilder: (context, i) => RiseIn(
                  key: ValueKey(s.guests[i].id),
                  delay: Duration(milliseconds: 30 * (i < 8 ? i : 8)),
                  child: _GuestTile(guest: s.guests[i], cancelled: e.cancelled),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addGuest(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => BlocProvider.value(value: context.read<EventCubit>(), child: const _AddGuestSheet()),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.event});

  final Event event;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final start = event.startsAt;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: BrandBackdrop(
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(JosentTokens.spaceSm, JosentTokens.spaceXs, JosentTokens.spaceSm, JosentTokens.spaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const BackButton(color: Colors.white),
                    const Spacer(),
                    if (!event.cancelled)
                      PopupMenuButton<void>(
                        iconColor: Colors.white,
                        itemBuilder: (_) => [PopupMenuItem(onTap: () => _confirmCancel(context), child: Text(t.cancelEvent))],
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg),
                  child: Column(
                    children: [
                      Text(
                        typeLabel(t, event.type).toUpperCase(),
                        style: josentStyle(size: 12, weight: FontWeight.w700, color: Colors.white.withValues(alpha: 0.75)).copyWith(letterSpacing: 3),
                      ),
                      const SizedBox(height: JosentTokens.spaceSm),
                      Semantics(
                        header: true,
                        child: Text(
                          event.title,
                          textAlign: TextAlign.center,
                          style: josentStyle(
                            size: 30,
                            weight: FontWeight.w700,
                            display: true,
                            color: const Color(0xFFF9D77E),
                          ).copyWith(fontStyle: FontStyle.italic),
                        ),
                      ),
                      if (start != null) ...[
                        const SizedBox(height: JosentTokens.spaceSm),
                        Text(longDay(start, locale), style: josentStyle(size: 14, color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext context) async {
    final t = L10n.of(context);
    final cubit = context.read<EventCubit>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.cancelEvent),
        content: Text(t.cancelEventBody),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.keepEvent)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.josent.danger),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.cancelEvent),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final err = await cubit.cancel();
    if (err != null && context.mounted) _toast(context, eventsErrorText(t, err));
  }
}

/// Reply counts: replies (as a share of guests), attending (in seats), waiting, declined.
class _Stats extends StatelessWidget {
  const _Stats({required this.stats});

  final EventStats stats;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final tiles = [
      (t.statReplies, '${(stats.replyRate * 100).round()} %', context.colors.primary),
      (t.statAttending, '${stats.attendingPlaces}', context.josent.success),
      (t.statPending, '${stats.pending}', context.josent.goldDeep),
      (t.statDeclined, '${stats.declined}', context.josent.danger),
    ];
    return Row(
      children: [
        for (final (i, (label, value, color)) in tiles.indexed) ...[
          if (i > 0) const SizedBox(width: JosentTokens.spaceSm),
          Expanded(
            child: Semantics(
              container: true,
              label: '$label: $value',
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: JosentTokens.spaceMd, horizontal: JosentTokens.spaceXs),
                decoration: BoxDecoration(color: context.colors.surfaceContainerLow, borderRadius: BorderRadius.circular(JosentTokens.radiusLg)),
                child: Column(
                  children: [
                    AnimatedSwitcher(
                      duration: JosentMotion.base(context),
                      transitionBuilder: (child, a) => ScaleTransition(
                        scale: a,
                        child: FadeTransition(opacity: a, child: child),
                      ),
                      child: Text(
                        value,
                        key: ValueKey(value),
                        style: josentStyle(size: 20, weight: FontWeight.w800, display: true, color: color),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelSmall?.copyWith(color: context.josent.inkMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Programme extends StatelessWidget {
  const _Programme({required this.parts});

  final List<EventPart> parts;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, container: true, child: Text(t.eventProgramme, style: context.text.titleLarge)),
        const SizedBox(height: JosentTokens.spaceSm),
        for (final p in parts)
          // One moment, one node for screen readers.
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
    );
  }
}

class _GuestTile extends StatelessWidget {
  const _GuestTile({required this.guest, required this.cancelled});

  final Guest guest;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final g = guest;
    final tone = switch (g.rsvp) {
      RsvpStatus.attending => PillTone.success,
      RsvpStatus.declined => PillTone.danger,
      RsvpStatus.pending => PillTone.warning,
    };
    final detail = [
      if (g.rsvp == RsvpStatus.attending) '${g.rsvpPlaces}/${t.placesCount(g.places)}' else t.placesCount(g.places),
      if (g.phone != null) g.phone!,
      if (g.rsvpNote.isNotEmpty) t.guestNote(g.rsvpNote),
    ].join(' · ');
    return ListTile(
      onTap: () => _actions(context),
      leading: CircleAvatar(
        backgroundColor: context.colors.primaryFixed,
        child: Text(
          initialsOf(g.name),
          style: josentStyle(size: 14, weight: FontWeight.w700, color: context.colors.primary),
        ),
      ),
      title: Text(g.name, style: context.text.titleMedium),
      subtitle: Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: StatusPill(rsvpLabel(t, g.rsvp), tone: tone),
    );
  }

  Future<void> _actions(BuildContext context) {
    final t = L10n.of(context);
    final cubit = context.read<EventCubit>();
    final link = context.read<EventsApi>().invitationLink(guest);
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(guest.name, style: sheet.text.titleLarge),
              subtitle: Text(link),
            ),
            ListTile(
              leading: const Icon(Icons.link_rounded),
              title: Text(t.copyInvitation),
              onTap: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (sheet.mounted) Navigator.pop(sheet);
                if (context.mounted) _toast(context, t.invitationCopied);
              },
            ),
            if (!cancelled)
              ListTile(
                leading: Icon(Icons.person_remove_rounded, color: context.josent.danger),
                title: Text(t.removeGuest, style: TextStyle(color: context.josent.danger)),
                onTap: () async {
                  Navigator.pop(sheet);
                  final err = await cubit.removeGuest(guest);
                  if (err != null && context.mounted) _toast(context, eventsErrorText(t, err));
                },
              ),
            const SizedBox(height: JosentTokens.spaceSm),
          ],
        ),
      ),
    );
  }
}

class _AddGuestSheet extends StatefulWidget {
  const _AddGuestSheet();

  @override
  State<_AddGuestSheet> createState() => _AddGuestSheetState();
}

class _AddGuestSheetState extends State<_AddGuestSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  var _places = 1;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final t = L10n.of(context);
    if (_name.text.trim().isEmpty) return setState(() => _error = t.guestNameRequired);
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await context.read<EventCubit>().addGuest(name: _name.text.trim(), phone: _phone.text.trim(), places: _places);
    if (!mounted) return;
    if (err == null) {
      final name = _name.text.trim();
      Navigator.pop(context);
      _toast(context, t.guestAdded(name));
    } else {
      setState(() {
        _busy = false;
        _error = eventsErrorText(t, err);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(JosentTokens.spaceXl, 0, JosentTokens.spaceXl, JosentTokens.spaceXl + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(t.eventAddGuest, style: context.text.titleLarge),
          const SizedBox(height: JosentTokens.spaceLg),
          JosentTextField(label: t.guestName, hint: t.guestNameHint, controller: _name),
          const SizedBox(height: JosentTokens.spaceMd),
          JosentTextField(label: t.guestPhone, hint: '6 XX XX XX XX', prefix: '+237 ', controller: _phone, keyboardType: TextInputType.phone),
          const SizedBox(height: JosentTokens.spaceMd),
          Row(
            children: [
              Expanded(child: Text(t.guestPlaces, style: context.text.titleSmall)),
              IconButton.filledTonal(
                onPressed: _places > 1 ? () => setState(() => _places--) : null,
                icon: const Icon(Icons.remove_rounded),
                tooltip: '−',
              ),
              SizedBox(
                width: 44,
                child: Text('$_places', textAlign: TextAlign.center, style: context.text.titleLarge, semanticsLabel: t.placesCount(_places)),
              ),
              IconButton.filledTonal(
                onPressed: _places < 20 ? () => setState(() => _places++) : null,
                icon: const Icon(Icons.add_rounded),
                tooltip: '+',
              ),
            ],
          ),
          SmoothSize(
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: JosentTokens.spaceMd),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: context.text.bodyMedium?.copyWith(color: context.josent.danger)),
                    ),
                  ),
          ),
          const SizedBox(height: JosentTokens.spaceLg),
          JosentButton(label: t.guestAdd, onPressed: _add, loading: _busy, expand: true),
        ],
      ),
    );
  }
}
