import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/auth_api.dart';
import '../../api/models.dart';

sealed class AuthEvent {
  const AuthEvent();
}

/// On launch: restore the saved session, then check it with the server.
class AuthStarted extends AuthEvent {
  const AuthStarted();
}

class AuthSignedIn extends AuthEvent {
  const AuthSignedIn(this.user);
  final User user;
}

/// The profile changed (onboarding, language, …).
class AuthUserChanged extends AuthEvent {
  const AuthUserChanged(this.user);
  final User user;
}

class AuthSignOutRequested extends AuthEvent {
  const AuthSignOutRequested();
}

/// The server refused the session (expired or revoked).
class AuthSessionExpired extends AuthEvent {
  const AuthSessionExpired();
}

enum AuthStatus { unknown, signedOut, signedIn }

class AuthState {
  const AuthState._(this.status, [this.user]);
  const AuthState.unknown() : this._(AuthStatus.unknown);
  const AuthState.signedOut() : this._(AuthStatus.signedOut);
  const AuthState.signedIn(User user) : this._(AuthStatus.signedIn, user);

  final AuthStatus status;
  final User? user;
}

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this.api) : super(const AuthState.unknown()) {
    api.client.onSessionExpired = () => add(const AuthSessionExpired());
    on<AuthStarted>(_started);
    on<AuthSignedIn>((e, emit) => emit(AuthState.signedIn(e.user)));
    on<AuthUserChanged>((e, emit) {
      if (state.status == AuthStatus.signedIn) emit(AuthState.signedIn(e.user));
    });
    on<AuthSignOutRequested>((e, emit) async {
      await api.signOut();
      emit(const AuthState.signedOut());
    });
    on<AuthSessionExpired>((e, emit) => emit(const AuthState.signedOut()));
  }

  final AuthApi api;

  Future<void> _started(AuthStarted e, Emitter<AuthState> emit) async {
    final store = api.client.store;
    if (await store.readTokens() == null) return emit(const AuthState.signedOut());
    // Show the saved user at once (works offline), then refresh it.
    final saved = await store.readUser();
    if (saved != null) emit(AuthState.signedIn(saved));
    try {
      emit(AuthState.signedIn(await api.me()));
    } on ApiException catch (err) {
      if (err.isUnauthorized) {
        await store.clear();
        emit(const AuthState.signedOut());
      } else if (saved == null) {
        emit(const AuthState.signedOut()); // offline or server error: keep the tokens for next time
      }
      // Otherwise keep the saved user.
    }
  }
}
