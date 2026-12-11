import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/events_api.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
import '../auth/auth_bloc.dart';
import '../discover/discover_cubit.dart';
import 'events_cubit.dart';
import 'format.dart';
import 'new_event_cubit.dart';

/// Screen 3.1: a new event with its type, title, a word for the guests and
/// the programme (one or more moments, each with a place and a time).
class NewEventPage extends StatelessWidget {
  const NewEventPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(create: (context) => NewEventCubit(context.read<EventsApi>()), child: const _NewEventForm());
}

class _Part {
  _Part() : name = TextEditingController(), place = TextEditingController();

  final TextEditingController name, place;
  DateTime? when;
  final key = UniqueKey();

  void dispose() {
    name.dispose();
    place.dispose();
  }
}

class _NewEventForm extends StatefulWidget {
  const _NewEventForm();

  @override
  State<_NewEventForm> createState() => _NewEventFormState();
}

class _NewEventFormState extends State<_NewEventForm> {
  var _type = EventType.wedding;
  final _title = TextEditingController();
  final _message = TextEditingController();
  final _parts = [_Part()];
  final _capacity = TextEditingController();
  bool _public = false;
  String? _city;
  GeoPoint? _at;
  bool _locating = false;
  bool _locateFailed = false;
  List<City>? _cities;

  Future<void> _choosePublic(bool public) async {
    setState(() => _public = public);
    context.read<NewEventCubit>().edited();
    if (!public || _cities != null) return;
    final profileCity = context.read<AuthBloc>().state.user?.city.toLowerCase() ?? '';
    try {
      final cities = await context.read<EventsApi>().cities();
      if (!mounted) return;
      setState(() {
        _cities = cities;
        _city ??= cities.where((c) => c.name.toLowerCase() == profileCity).firstOrNull?.slug;
      });
    } on Object {
      // The list stays empty; choosing a city will be asked again on submit.
    }
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _locateFailed = false;
    });
    final res = await context.read<DiscoverCubit>().location.current();
    if (!mounted) return;
    setState(() {
      _locating = false;
      _at = res.point;
      _locateFailed = res.point == null;
    });
  }

  @override
  void dispose() {
    _capacity.dispose();
    _title.dispose();
    _message.dispose();
    for (final p in _parts) {
      p.dispose();
    }
    super.dispose();
  }

  Future<void> _pickWhen(_Part p) async {
    final now = DateTime.now();
    final initial = p.when ?? _parts.map((x) => x.when).whereType<DateTime>().lastOrNull ?? DateTime(now.year, now.month, now.day + 14, 10);
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 3),
    );
    if (day == null || !mounted) return;
    final tod = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(initial));
    if (tod == null || !mounted) return;
    setState(() => p.when = DateTime(day.year, day.month, day.day, tod.hour, tod.minute));
    if (mounted) context.read<NewEventCubit>().edited();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    context.read<NewEventCubit>().submit(
      type: _type,
      title: _title.text,
      message: _message.text,
      parts: [for (final p in _parts) PartDraft(name: p.name.text, place: p.place.text, when: p.when)],
      isPublic: _public,
      city: _city,
      at: _at,
      capacity: _capacity.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    return BlocConsumer<NewEventCubit, NewEventState>(
      listener: (context, s) {
        if (s.created != null) {
          context.read<EventsCubit>().upsert(s.created!);
          context.pushReplacement(Routes.event(s.created!.id), extra: s.created);
        }
      },
      builder: (context, s) {
        final problem = switch (s.problem) {
          NewEventProblem.titleMissing => t.newEventTitleRequired,
          NewEventProblem.partIncomplete => t.newEventPartRequired,
          NewEventProblem.cityMissing => t.eventCityRequired,
          NewEventProblem.capacityInvalid => t.eventCapacityInvalid,
          null => s.error == null ? null : eventsErrorText(t, s.error!),
        };
        return Scaffold(
          appBar: AppBar(title: Text(t.eventsNew)),
          body: SafeArea(
            // A short form: built whole, so nothing typed scrolls out of the tree.
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(JosentTokens.spaceXl, JosentTokens.spaceSm, JosentTokens.spaceXl, JosentTokens.space2xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RiseIn(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.newEventType, style: context.text.titleSmall),
                        const SizedBox(height: JosentTokens.spaceSm),
                        Wrap(
                          spacing: JosentTokens.spaceSm,
                          runSpacing: JosentTokens.spaceSm,
                          children: [
                            for (final type in EventType.values)
                              ChoiceChip(label: Text(typeLabel(t, type)), selected: _type == type, onSelected: (_) => setState(() => _type = type)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: JosentTokens.spaceXl),
                  RiseIn(
                    delay: const Duration(milliseconds: 60),
                    child: JosentTextField(
                      label: t.newEventName,
                      hint: t.newEventNameHint,
                      controller: _title,
                      onChanged: (_) => context.read<NewEventCubit>().edited(),
                      error: s.problem == NewEventProblem.titleMissing ? t.newEventTitleRequired : null,
                    ),
                  ),
                  const SizedBox(height: JosentTokens.spaceLg),
                  RiseIn(
                    delay: const Duration(milliseconds: 120),
                    child: JosentTextField(label: t.newEventMessage, hint: t.newEventMessageHint, controller: _message),
                  ),
                  const SizedBox(height: JosentTokens.space2xl),
                  Semantics(header: true, container: true, child: Text(t.visibilityTitle, style: context.text.titleLarge)),
                  const SizedBox(height: JosentTokens.spaceMd),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _VisibilityOption(
                          icon: Icons.lock_rounded,
                          title: t.visibilityPrivate,
                          body: t.visibilityPrivateBody,
                          selected: !_public,
                          onTap: () => _choosePublic(false),
                        ),
                      ),
                      const SizedBox(width: JosentTokens.spaceMd),
                      Expanded(
                        child: _VisibilityOption(
                          icon: Icons.public_rounded,
                          title: t.visibilityPublic,
                          body: t.visibilityPublicBody,
                          selected: _public,
                          onTap: () => _choosePublic(true),
                        ),
                      ),
                    ],
                  ),
                  SmoothSize(
                    child: !_public
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: JosentTokens.spaceLg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ExcludeSemantics(child: Text(t.eventCity, style: context.text.titleSmall)),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  // Rebuilt once the cities arrive, to show the one from the profile.
                                  key: ValueKey(_cities?.length ?? 0),
                                  initialValue: _city,
                                  isExpanded: true,
                                  hint: Text(t.eventCity),
                                  decoration: InputDecoration(
                                    prefixIcon: const Icon(Icons.location_city_rounded),
                                    errorText: s.problem == NewEventProblem.cityMissing ? t.eventCityRequired : null,
                                  ),
                                  items: [
                                    for (final c in _cities ?? const <City>[])
                                      DropdownMenuItem(value: c.slug, child: Text(c.region.isEmpty ? c.name : '${c.name} · ${c.region}')),
                                  ],
                                  onChanged: (v) {
                                    setState(() => _city = v);
                                    context.read<NewEventCubit>().edited();
                                  },
                                ),
                                const SizedBox(height: JosentTokens.spaceMd),
                                OutlinedButton.icon(
                                  onPressed: _locating ? null : _locate,
                                  icon: _locating
                                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                      : Icon(_at == null ? Icons.my_location_rounded : Icons.check_circle_rounded),
                                  label: Text(_at != null ? t.eventAtVenueSet : (_locateFailed ? t.eventAtVenueFailed : t.eventAtVenue)),
                                  style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
                                ),
                                const SizedBox(height: JosentTokens.spaceMd),
                                JosentTextField(
                                  label: t.eventCapacity,
                                  hint: t.eventCapacityHint,
                                  controller: _capacity,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => context.read<NewEventCubit>().edited(),
                                  error: s.problem == NewEventProblem.capacityInvalid ? t.eventCapacityInvalid : null,
                                ),
                              ],
                            ),
                          ),
                  ),
                  const SizedBox(height: JosentTokens.space2xl),
                  Semantics(header: true, container: true, child: Text(t.newEventProgramme, style: context.text.titleLarge)),
                  const SizedBox(height: 2),
                  Text(t.newEventProgrammeHint, style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
                  const SizedBox(height: JosentTokens.spaceMd),
                  SmoothSize(
                    child: Column(
                      children: [
                        for (final (i, p) in _parts.indexed)
                          RiseIn(
                            key: p.key,
                            child: _PartCard(
                              index: i,
                              part: p,
                              locale: locale,
                              onPickWhen: () => _pickWhen(p),
                              onRemove: _parts.length == 1 ? null : () => setState(() => _parts.remove(p..dispose())),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: JosentButton(
                      label: t.newEventAddPart,
                      icon: Icons.add_rounded,
                      kind: JosentButtonKind.ghost,
                      onPressed: _parts.length >= 10 ? null : () => setState(() => _parts.add(_Part())),
                    ),
                  ),
                  const SizedBox(height: JosentTokens.spaceLg),
                  SmoothSize(
                    child: problem == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(bottom: JosentTokens.spaceMd),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(problem, style: context.text.bodyMedium?.copyWith(color: context.josent.danger)),
                            ),
                          ),
                  ),
                  JosentButton(label: t.newEventCreate, onPressed: _submit, loading: s.submitting, expand: true),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Private or public, as a card that lights up when chosen.
class _VisibilityOption extends StatelessWidget {
  const _VisibilityOption({required this.icon, required this.title, required this.body, required this.selected, required this.onTap});

  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      container: true,
      child: PressableScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: JosentMotion.base(context),
          curve: JosentTokens.ease,
          padding: const EdgeInsets.all(JosentTokens.spaceLg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
            color: selected ? c.primaryFixed : c.surfaceContainerLow,
            border: Border.all(color: selected ? c.primary : c.outlineVariant, width: selected ? 2 : 1),
            boxShadow: selected ? [BoxShadow(color: c.primary.withValues(alpha: 0.18), blurRadius: 16, offset: const Offset(0, 6))] : const [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: c.primary),
                  const Spacer(),
                  AnimatedScale(
                    scale: selected ? 1 : 0,
                    duration: JosentMotion.base(context),
                    child: Icon(Icons.check_circle_rounded, size: 20, color: c.primary),
                  ),
                ],
              ),
              const SizedBox(height: JosentTokens.spaceSm),
              Text(title, style: context.text.titleMedium),
              const SizedBox(height: 2),
              Text(body, style: context.text.bodySmall?.copyWith(color: context.josent.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartCard extends StatelessWidget {
  const _PartCard({required this.index, required this.part, required this.locale, required this.onPickWhen, this.onRemove});

  final int index;
  final _Part part;
  final String locale;
  final VoidCallback onPickWhen;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = L10n.of(context);
    final when = part.when;
    return Padding(
      padding: const EdgeInsets.only(bottom: JosentTokens.spaceMd),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(JosentTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: context.colors.primary,
                    child: Text(
                      '${index + 1}',
                      style: josentStyle(size: 13, weight: FontWeight.w700, color: context.colors.onPrimary),
                    ),
                  ),
                  const Spacer(),
                  if (onRemove != null) IconButton(onPressed: onRemove, tooltip: t.newEventRemovePart, icon: const Icon(Icons.close_rounded)),
                ],
              ),
              const SizedBox(height: JosentTokens.spaceSm),
              JosentTextField(
                label: t.newEventPartName,
                hint: t.newEventPartNameHint,
                controller: part.name,
                onChanged: (_) => context.read<NewEventCubit>().edited(),
              ),
              const SizedBox(height: JosentTokens.spaceMd),
              JosentTextField(label: t.newEventPartPlace, hint: t.newEventPartPlaceHint, controller: part.place),
              const SizedBox(height: JosentTokens.spaceMd),
              ExcludeSemantics(child: Text(t.newEventPartWhen, style: context.text.titleSmall)),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: onPickWhen,
                icon: const Icon(Icons.event_rounded),
                label: Text(
                  when == null ? t.newEventPickWhen : '${longDay(when, locale)} · ${time(when, locale)}',
                  semanticsLabel: '${t.newEventPartWhen}: ${when == null ? t.newEventPickWhen : '${longDay(when, locale)} ${time(when, locale)}'}',
                ),
                style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
