import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/auth_api.dart';
import '../../api/models.dart';

class OnboardingState {
  const OnboardingState({this.name = '', this.city = '', this.intents = const {}, this.saving = false, this.failed = false, this.networkError = false});

  final String name;
  final String city;
  final Set<UserIntent> intents;
  final bool saving;
  final bool failed;
  final bool networkError;

  OnboardingState copyWith({String? name, String? city, Set<UserIntent>? intents, bool? saving, bool? failed, bool? networkError}) => OnboardingState(
        name: name ?? this.name,
        city: city ?? this.city,
        intents: intents ?? this.intents,
        saving: saving ?? this.saving,
        failed: failed ?? this.failed,
        networkError: networkError ?? this.networkError,
      );
}

/// Screen 1.4. Both "C'est parti" and "Passer" save, so onboarding is not asked again.
class OnboardingCubit extends Cubit<OnboardingState> {
  OnboardingCubit(this.api) : super(const OnboardingState());

  final AuthApi api;

  void nameChanged(String v) => emit(state.copyWith(name: v, failed: false));
  void cityChanged(String v) => emit(state.copyWith(city: v, failed: false));

  void toggleIntent(UserIntent i) {
    final s = {...state.intents};
    s.contains(i) ? s.remove(i) : s.add(i);
    emit(state.copyWith(intents: s, failed: false));
  }

  Future<User?> submit({required String language}) => _save(() => api.updateProfile(
        name: state.name.trim(),
        city: state.city.trim(),
        intents: UserIntent.values.where(state.intents.contains).toList(),
        language: language,
      ));

  Future<User?> skip({required String language}) => _save(() => api.updateProfile(language: language));

  Future<User?> _save(Future<User> Function() call) async {
    if (state.saving) return null;
    emit(state.copyWith(saving: true, failed: false));
    try {
      final u = await call();
      emit(state.copyWith(saving: false));
      return u;
    } on ApiException catch (e) {
      emit(state.copyWith(saving: false, failed: true, networkError: e.isNetwork));
      return null;
    }
  }
}
