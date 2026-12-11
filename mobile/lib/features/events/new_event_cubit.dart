import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';

enum NewEventProblem { titleMissing, partIncomplete, cityMissing, capacityInvalid }

class NewEventState {
  const NewEventState({this.submitting = false, this.problem, this.error, this.created});

  final bool submitting;

  /// Something to fix in the form before sending.
  final NewEventProblem? problem;

  /// The server refused or could not be reached.
  final ApiException? error;
  final Event? created;
}

/// A draft moment of the programme, as typed.
class PartDraft {
  const PartDraft({this.name = '', this.place = '', this.when});

  final String name;
  final String place;
  final DateTime? when;
}

/// Creates an event (screen 3.1). Checks the form first, then sends it.
class NewEventCubit extends Cubit<NewEventState> {
  NewEventCubit(this.api) : super(const NewEventState());

  final EventsApi api;

  /// The user changed the form: a problem shown from the last attempt no longer applies.
  void edited() {
    if (state.problem != null || state.error != null) emit(const NewEventState());
  }

  /// A public event is listed in [city] (a slug from /v1/cities), at the
  /// venue's position [at] when given, with an optional [capacity] (as typed).
  Future<void> submit({
    required EventType type,
    required String title,
    String message = '',
    required List<PartDraft> parts,
    bool isPublic = false,
    String? city,
    GeoPoint? at,
    String capacity = '',
  }) async {
    if (state.submitting) return;
    if (title.trim().isEmpty) return emit(const NewEventState(problem: NewEventProblem.titleMissing));
    if (isPublic && (city == null || city.isEmpty)) return emit(const NewEventState(problem: NewEventProblem.cityMissing));
    final places = capacity.trim().isEmpty ? null : int.tryParse(capacity.replaceAll(RegExp(r'[\s.]'), ''));
    if (isPublic && capacity.trim().isNotEmpty && (places == null || places < 1 || places > 100000)) {
      return emit(const NewEventState(problem: NewEventProblem.capacityInvalid));
    }
    if (parts.isEmpty || parts.any((p) => p.name.trim().isEmpty || p.when == null)) {
      return emit(const NewEventState(problem: NewEventProblem.partIncomplete));
    }
    emit(const NewEventState(submitting: true));
    try {
      final e = await api.create(
        type: type,
        title: title.trim(),
        message: message.trim(),
        parts: [for (final p in parts) EventPart(name: p.name.trim(), place: p.place.trim(), startsAt: p.when!)],
        isPublic: isPublic,
        city: city,
        at: at,
        capacity: places,
      );
      emit(NewEventState(created: e));
    } on ApiException catch (e) {
      emit(NewEventState(error: e));
    }
  }
}
