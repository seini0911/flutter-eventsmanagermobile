import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../api/events_api.dart';
import '../../app/router.dart';
import '../../design/design.dart';
import '../../l10n/gen/app_localizations.dart';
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

  @override
  void dispose() {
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
