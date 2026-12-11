import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/events_api.dart';
import '../events/events_cubit.dart' show LoadStatus;
import 'location.dart';

/// Where "near me" is measured from.
enum Origin { device, city, none }

class DiscoverState {
  const DiscoverState({
    this.status = LoadStatus.loading,
    this.events = const [],
    this.origin = Origin.none,
    this.cityName = '',
    this.issue,
    this.query = '',
    this.type,
    this.error,
  });

  final LoadStatus status;
  final List<PublicEvent> events;
  final Origin origin;

  /// The city used as origin, when not the device's position.
  final String cityName;

  /// Why the device's position was not used.
  final LocationIssue? issue;
  final String query;
  final EventType? type;
  final ApiException? error;

  /// Within [nearKm] of the origin; all events when there is no origin.
  static const nearKm = 50.0;
  List<PublicEvent> get near => origin == Origin.none ? events : events.where((e) => (e.distanceKm ?? 0) <= nearKm).toList();
  List<PublicEvent> get elsewhere => origin == Origin.none ? const [] : events.where((e) => (e.distanceKm ?? 0) > nearKm).toList();

  DiscoverState copyWith({
    LoadStatus? status,
    List<PublicEvent>? events,
    Origin? origin,
    String? cityName,
    LocationIssue? Function()? issue,
    String? query,
    EventType? Function()? type,
    ApiException? Function()? error,
  }) => DiscoverState(
    status: status ?? this.status,
    events: events ?? this.events,
    origin: origin ?? this.origin,
    cityName: cityName ?? this.cityName,
    issue: issue == null ? this.issue : issue(),
    query: query ?? this.query,
    type: type == null ? this.type : type(),
    error: error == null ? this.error : error(),
  );
}

/// Public events around the user: from the device's position when allowed,
/// else from the city in their profile, else across the country.
class DiscoverCubit extends Cubit<DiscoverState> {
  DiscoverCubit(this.api, this.location) : super(const DiscoverState());

  final EventsApi api;
  final LocationSource location;

  GeoPoint? _point;
  String? _citySlug;
  List<City>? _cities;
  bool _located = false;

  /// First load (asks for the position once), or a refresh.
  Future<void> load({required String profileCity}) async {
    if (!_located) {
      await locate(profileCity: profileCity);
    } else {
      await _fetch();
    }
  }

  /// Asks for the device's position again (e.g. after "use my position").
  Future<void> locate({required String profileCity}) async {
    _located = true;
    if (state.events.isEmpty) emit(state.copyWith(status: LoadStatus.loading));
    final res = await location.current();
    if (res.point != null) {
      _point = res.point;
      _citySlug = null;
      emit(state.copyWith(origin: Origin.device, cityName: '', issue: () => null));
    } else {
      _point = null;
      final city = await _cityNamed(profileCity);
      _citySlug = city?.slug;
      emit(state.copyWith(origin: city == null ? Origin.none : Origin.city, cityName: city?.name ?? '', issue: () => res.issue));
    }
    await _fetch();
  }

  Future<void> search(String q) async {
    if (q.trim() == state.query) return;
    emit(state.copyWith(query: q.trim()));
    await _fetch();
  }

  Future<void> filter(EventType? type) async {
    emit(state.copyWith(type: () => type));
    await _fetch();
  }

  /// Forgets everything (another user signed in, or nobody).
  void reset() {
    _point = null;
    _citySlug = null;
    _located = false;
    emit(const DiscoverState());
  }

  Future<void> _fetch() async {
    try {
      final events = await api.discover(at: _point, city: _citySlug, type: state.type, q: state.query);
      emit(state.copyWith(status: LoadStatus.ready, events: events, error: () => null));
    } on ApiException catch (e) {
      emit(state.copyWith(status: state.events.isEmpty ? LoadStatus.failed : LoadStatus.ready, error: () => e));
    }
  }

  /// The listed city matching the profile's city name, ignoring case and accents.
  Future<City?> _cityNamed(String name) async {
    final want = _fold(name);
    if (want.isEmpty) return null;
    try {
      _cities ??= await api.cities();
    } on ApiException {
      return null;
    }
    return _cities!.where((c) => _fold(c.name) == want || c.slug == want).firstOrNull;
  }

  static String _fold(String s) {
    const from = 'àâäáãéèêëíìîïóòôöõúùûüçñ', to = 'aaaaaeeeeiiiiooooouuuucn';
    final b = StringBuffer();
    for (final ch in s.trim().toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i < 0 ? ch : to[i]);
    }
    return b.toString();
  }
}
