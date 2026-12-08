import '../../l10n/gen/app_localizations.dart';
import 'sign_in_cubit.dart';

/// Whole seconds left until [t], rounded up (0.2 s left shows as 1 s).
int secondsUntil(DateTime t, DateTime now) => (t.difference(now).inMilliseconds + 999) ~/ 1000;

/// "00:42" for a number of seconds.
String mmss(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

String signInErrorText(L10n t, SignInError e, {DateTime? retryAt, DateTime? now}) => switch (e) {
      SignInError.network => t.errorNetwork,
      SignInError.invalidPhone => t.errorInvalidPhone,
      SignInError.invalidCode => t.errorInvalidCode,
      SignInError.rateLimited => t.errorRateLimited(mmss(retryAt == null ? 60 : secondsUntil(retryAt, now ?? DateTime.now()))),
      SignInError.generic => t.errorGeneric,
    };

/// The error to show now: a "too many attempts" wait disappears once it is over.
SignInError? visibleError(SignInState s, DateTime now) =>
    s.error == SignInError.rateLimited && s.retryAt != null && !now.isBefore(s.retryAt!) ? null : s.error;
