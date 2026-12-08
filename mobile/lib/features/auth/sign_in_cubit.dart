import 'package:flutter_bloc/flutter_bloc.dart';

import '../../api/api_error.dart';
import '../../api/auth_api.dart';
import '../../api/models.dart';
import 'phone.dart';

enum SignInError { network, invalidPhone, invalidCode, rateLimited, generic }

class SignInState {
  const SignInState({
    this.digits = '',
    this.channel = CodeChannel.sms,
    this.sending = false,
    this.sentTo,
    this.resendAt,
    this.code = '',
    this.verifying = false,
    this.error,
    this.retryAt,
    this.attempt = 0,
  });

  /// Local part of the phone as typed (digits only).
  final String digits;
  final CodeChannel channel;
  final bool sending;

  /// The number a code was sent to (E.164); null before the first code.
  final String? sentTo;

  /// When a new code may be requested.
  final DateTime? resendAt;
  final String code;
  final bool verifying;
  final SignInError? error;

  /// For [SignInError.rateLimited]: when to try again.
  final DateTime? retryAt;

  /// Counts failed verifications, so the UI can replay its error animation.
  final int attempt;

  bool get phoneValid => CmPhone.isValid(digits);
  bool get codeComplete => code.length == 6;

  SignInState copyWith({
    String? digits,
    CodeChannel? channel,
    bool? sending,
    String? sentTo,
    DateTime? resendAt,
    String? code,
    bool? verifying,
    SignInError? Function()? error,
    DateTime? Function()? retryAt,
    int? attempt,
  }) =>
      SignInState(
        digits: digits ?? this.digits,
        channel: channel ?? this.channel,
        sending: sending ?? this.sending,
        sentTo: sentTo ?? this.sentTo,
        resendAt: resendAt ?? this.resendAt,
        code: code ?? this.code,
        verifying: verifying ?? this.verifying,
        error: error != null ? error() : this.error,
        retryAt: retryAt != null ? retryAt() : this.retryAt,
        attempt: attempt ?? this.attempt,
      );
}

/// Screens 1.2 (phone) and 1.3 (code): one flow, one state.
class SignInCubit extends Cubit<SignInState> {
  SignInCubit(this.api, {DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const SignInState());

  final AuthApi api;
  final DateTime Function() _now;

  void phoneChanged(String input) {
    final d = CmPhone.digits(input);
    if (d != state.digits) emit(state.copyWith(digits: d, error: () => null));
  }

  void channelChanged(CodeChannel c) => emit(state.copyWith(channel: c));

  /// Sends a code to the typed number. Returns true when sent.
  Future<bool> requestCode({required String language}) async {
    if (!state.phoneValid || state.sending) return false;
    emit(state.copyWith(sending: true, error: () => null));
    try {
      final r = await api.requestCode('+237${state.digits}', language: language, channel: state.channel);
      emit(state.copyWith(
        sending: false,
        sentTo: r.phone,
        resendAt: _now().add(Duration(seconds: r.resendAfter)),
        code: '',
        error: () => null,
        retryAt: () => null,
      ));
      return true;
    } on ApiException catch (e) {
      _fail(e, sending: false);
      return false;
    }
  }

  /// Sends a new code, optionally by another channel ("Recevoir par WhatsApp").
  Future<bool> resend({required String language, CodeChannel? channel}) async {
    if (!canResend) return false;
    if (channel != null) emit(state.copyWith(channel: channel));
    return requestCode(language: language);
  }

  bool get canResend => !state.sending && state.resendAt != null && !_now().isBefore(state.resendAt!);

  void codeChanged(String input) {
    final c = input.replaceAll(RegExp(r'\D'), '');
    final code = c.length > 6 ? c.substring(0, 6) : c;
    if (code != state.code) emit(state.copyWith(code: code, error: state.error == SignInError.rateLimited ? null : () => null));
  }

  /// Checks the code; returns the user when signed in.
  Future<User?> verify({required String device}) async {
    final phone = state.sentTo;
    if (phone == null || !state.codeComplete || state.verifying || isLocked) return null;
    emit(state.copyWith(verifying: true, error: () => null));
    try {
      final user = await api.verify(phone, state.code, device: device);
      emit(const SignInState()); // nothing of the flow is kept once signed in
      return user;
    } on ApiException catch (e) {
      _fail(e, verifying: false, clearCode: true);
      return null;
    }
  }

  bool get isLocked => state.retryAt != null && _now().isBefore(state.retryAt!);

  /// Back to screen 1.2 to change the number.
  void editNumber() => emit(state.copyWith(code: '', error: () => null));

  void _fail(ApiException e, {bool? sending, bool? verifying, bool clearCode = false}) {
    final kind = switch (e.code) {
      'network' => SignInError.network,
      'invalid_phone' => SignInError.invalidPhone,
      'invalid_code' => SignInError.invalidCode,
      'rate_limited' => SignInError.rateLimited,
      _ => SignInError.generic,
    };
    emit(state.copyWith(
      sending: sending,
      verifying: verifying,
      code: clearCode ? '' : null,
      error: () => kind,
      retryAt: () => kind == SignInError.rateLimited ? _now().add(Duration(seconds: e.retryAfter ?? 60)) : null,
      attempt: state.attempt + 1,
    ));
  }
}
