import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';

class EventState {
  const EventState({this.event, this.guests = const [], this.loading = true, this.error});

  final Event? event;
  final List<Guest> guests;
  final bool loading;
  final ApiException? error;

  EventState copyWith({Event? event, List<Guest>? guests, bool? loading, ApiException? error, bool clearError = false}) => EventState(
    event: event ?? this.event,
    guests: guests ?? this.guests,
    loading: loading ?? this.loading,
    error: clearError ? null : error ?? this.error,
  );
}

/// One event with its guests (screen 3.4).
class EventCubit extends Cubit<EventState> {
  EventCubit(this.api, this.id, {Event? initial, this.onChanged}) : super(EventState(event: initial));

  final EventsApi api;
  final String id;

  /// Told when the event's details or counts change (to refresh the list).
  final void Function(Event)? onChanged;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final both = await Future.wait<Object>([api.get(id), api.guests(id)]);
      emit(EventState(event: both[0] as Event, guests: both[1] as List<Guest>, loading: false));
    } on ApiException catch (e) {
      emit(state.copyWith(loading: false, error: e));
    }
  }

  Future<void> _refreshEvent() async {
    try {
      final e = await api.get(id);
      emit(state.copyWith(event: e));
      onChanged?.call(e);
    } on ApiException {
      // The list stays as it is; the next load corrects the counts.
    }
  }

  /// Adds a guest. Returns the error to show, or null when added.
  Future<ApiException?> addGuest({required String name, String phone = '', int places = 1}) async {
    try {
      final g = await api.addGuest(id, name: name, phone: phone, places: places);
      final guests = [...state.guests, g]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      emit(state.copyWith(guests: guests));
      await _refreshEvent();
      return null;
    } on ApiException catch (e) {
      return e;
    }
  }

  Future<ApiException?> removeGuest(Guest g) async {
    final before = state.guests;
    emit(
      state.copyWith(
        guests: [
          for (final x in before)
            if (x.id != g.id) x,
        ],
      ),
    );
    try {
      await api.removeGuest(id, g.id);
      await _refreshEvent();
      return null;
    } on ApiException catch (e) {
      emit(state.copyWith(guests: before));
      return e;
    }
  }

  Future<ApiException?> cancel() async {
    try {
      final e = await api.cancel(id);
      emit(state.copyWith(event: e));
      onChanged?.call(e);
      return null;
    } on ApiException catch (e) {
      return e;
    }
  }
}
