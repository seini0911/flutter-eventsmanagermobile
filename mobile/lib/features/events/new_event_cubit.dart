import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';

enum NewEventProblem { titleMissing, partIncomplete }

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

  Future<void> submit({required EventType type, required String title, String message = '', required List<PartDraft> parts}) async {
    if (state.submitting) return;
    if (title.trim().isEmpty) return emit(const NewEventState(problem: NewEventProblem.titleMissing));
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
      );
      emit(NewEventState(created: e));
    } on ApiException catch (e) {
      emit(NewEventState(error: e));
    }
  }
}
