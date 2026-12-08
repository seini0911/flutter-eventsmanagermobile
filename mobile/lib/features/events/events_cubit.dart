import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';

enum LoadStatus { loading, ready, failed }

class EventsState {
  const EventsState({this.status = LoadStatus.loading, this.events = const [], this.error});

  final LoadStatus status;
  final List<Event> events;
  final ApiException? error;
}

/// The organiser's events (Events tab). Kept above the tab so a new or
/// changed event shows at once when going back to the list.
class EventsCubit extends Cubit<EventsState> {
  EventsCubit(this.api) : super(const EventsState());

  final EventsApi api;

  Future<void> load() async {
    if (state.events.isEmpty) emit(const EventsState());
    try {
      emit(EventsState(status: LoadStatus.ready, events: await api.mine()));
    } on ApiException catch (e) {
      emit(EventsState(status: state.events.isEmpty ? LoadStatus.failed : LoadStatus.ready, events: state.events, error: e));
    }
  }

  /// Forgets the list (another user signed in, or nobody).
  void reset() => emit(const EventsState());

  /// Puts a created or changed event in the list (then reloads for the server's order).
  void upsert(Event e) {
    final others = state.events.where((x) => x.id != e.id);
    emit(EventsState(status: LoadStatus.ready, events: [e, ...others]));
    load();
  }
}
