import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';
import 'events_cubit.dart' show LoadStatus;

class ParticipationsState {
  const ParticipationsState({this.status = LoadStatus.loading, this.items = const [], this.error});

  final LoadStatus status;
  final List<Participation> items;
  final ApiException? error;

  /// My place at a public event, if I joined it.
  Participation? forEvent(String id) => items.where((p) => p.eventId == id).firstOrNull;
}

/// The events I am a guest of ("J'y participe"): public events I joined and
/// invitations sent to my phone number.
class ParticipationsCubit extends Cubit<ParticipationsState> {
  ParticipationsCubit(this.api) : super(const ParticipationsState());

  final EventsApi api;

  Future<void> load() async {
    try {
      emit(ParticipationsState(status: LoadStatus.ready, items: await api.participations()));
    } on ApiException catch (e) {
      emit(ParticipationsState(status: state.items.isEmpty ? LoadStatus.failed : LoadStatus.ready, items: state.items, error: e));
    }
  }

  void reset() => emit(const ParticipationsState());
}
