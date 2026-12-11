import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';
import '../../app/aurora.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../events/format.dart';
import '../events/participations_cubit.dart';
import 'look.dart';

/// A private invitation sent to my number, opened in the app: the same
/// content as the guest page on the web, with the reply buttons.
class InvitationPage extends StatefulWidget {
  const InvitationPage({super.key, required this.code});

  final String code;

  @override
  State<InvitationPage> createState() => _InvitationPageState();
}

class _InvitationPageState extends State<InvitationPage> {
  Invitation? _inv;
  ApiException? _error;
  bool _busy = false;
  int _places = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final inv = await context.read<EventsApi>().invitation(widget.code);
      if (!mounted) return;
      setState(() {
        _inv = inv;
        _error = null;
        _places = inv.rsvpPlaces > 0 ? inv.rsvpPlaces : inv.places;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _reply(bool attending) async {
    final t = L10n.of(context);
    final api = context.read<EventsApi>(), list = context.read<ParticipationsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final inv = await api.reply(widget.code, attending: attending, places: attending ? _places : 0);
      if (!mounted) return;
      setState(() => _inv = inv);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(t.replySaved), behavior: SnackBarBehavior.floating));
      await list.load();
    } on ApiException catch (e) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(eventsErrorText(t, e)), behavior: SnackBarBehavior.floating));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final inv = _inv;
    if (inv == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: t.discoverLoadError,
                  action: JosentButton(label: t.retry, onPressed: _load),
                ),
        ),
      );
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final colors = typeColors(inv.type);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(JosentTokens.spaceLg, JosentTokens.spaceSm, JosentTokens.spaceLg, JosentTokens.space2xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GlassIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                      onPressed: context.pop,
                    ),
                    const SizedBox(height: JosentTokens.spaceXl),
                    Center(child: RiseIn(child: Eyebrow(t.invitationTitle))),
                    const SizedBox(height: JosentTokens.spaceMd),
                    RiseIn(
                      delay: const Duration(milliseconds: 60),
                      child: Semantics(
                        header: true,
                        container: true,
                        child: Text(
                          inv.title,
                          textAlign: TextAlign.center,
                          style: josentStyle(size: 30, weight: FontWeight.w800, display: true, height: 1.1, color: Colors.white),
                        ),
                      ),
                    ),
                    const SizedBox(height: JosentTokens.spaceSm),
                    Center(
                      child: Text(
                        '${t.byHost(inv.host)} · ${t.invitationFor(inv.guestName)}',
                        textAlign: TextAlign.center,
                        style: josentStyle(size: 14, color: Colors.white.withValues(alpha: 0.85)),
                      ),
                    ),
                    if (inv.table.isNotEmpty) ...[
                      const SizedBox(height: JosentTokens.spaceSm),
                      Center(
                        child: GlassPanel(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          radius: 12,
                          child: Text(
                            t.invitationTable(inv.table),
                            style: josentStyle(size: 13, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(JosentTokens.spaceXl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (inv.message.isNotEmpty) ...[
                  Text(
                    '« ${inv.message} »',
                    textAlign: TextAlign.center,
                    style: context.text.bodyLarge?.copyWith(fontStyle: FontStyle.italic, height: 1.5),
                  ),
                  const SizedBox(height: JosentTokens.spaceXl),
                ],
                Semantics(header: true, container: true, child: Text(t.eventProgramme, style: context.text.titleLarge)),
                const SizedBox(height: JosentTokens.spaceSm),
                for (final p in inv.parts)
                  Semantics(
                    container: true,
                    child: JosentCard(
                      child: Row(
                        children: [
                          Text(
                            time(p.startsAt, locale),
                            style: josentStyle(size: 17, weight: FontWeight.w800, display: true, color: context.colors.primary),
                          ),
                          const SizedBox(width: JosentTokens.spaceLg),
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
                const SizedBox(height: JosentTokens.spaceXl),
                if (inv.cancelled)
                  Text(
                    t.eventCancelledBanner,
                    textAlign: TextAlign.center,
                    style: context.text.titleMedium?.copyWith(color: context.josent.danger),
                  )
                else ...[
                  if (inv.rsvp != RsvpStatus.pending)
                    Center(
                      child: StatusPill(
                        inv.rsvp == RsvpStatus.attending ? '${rsvpLabel(t, inv.rsvp)} · ${t.placesCount(inv.rsvpPlaces)}' : rsvpLabel(t, inv.rsvp),
                        tone: inv.rsvp == RsvpStatus.attending ? PillTone.success : PillTone.danger,
                      ),
                    ),
                  if (inv.places > 1) ...[
                    const SizedBox(height: JosentTokens.spaceLg),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          tooltip: t.decreasePlaces,
                          onPressed: _places > 1 ? () => setState(() => _places--) : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        SizedBox(
                          width: 120,
                          child: Text(t.placesCount(_places), textAlign: TextAlign.center, style: context.text.titleMedium),
                        ),
                        IconButton.filledTonal(
                          tooltip: t.increasePlaces,
                          onPressed: _places < inv.places ? () => setState(() => _places++) : null,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: JosentTokens.spaceLg),
                  JosentButton(
                    label: t.replyAttending,
                    icon: Icons.check_circle_rounded,
                    expand: true,
                    loading: _busy,
                    onPressed: () => _reply(true),
                  ),
                  const SizedBox(height: JosentTokens.spaceSm),
                  JosentButton(label: t.replyDeclined, kind: JosentButtonKind.secondary, expand: true, onPressed: _busy ? null : () => _reply(false)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
