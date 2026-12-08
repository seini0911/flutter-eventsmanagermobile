/// A failed API call. [status] is 0 when the server could not be reached.
class ApiException implements Exception {
  const ApiException({required this.status, required this.code, this.message = '', this.retryAfter});

  const ApiException.network() : this(status: 0, code: 'network');

  final int status;

  /// Machine-readable reason from the API (`invalid_phone`, `invalid_code`,
  /// `rate_limited`, …), or `network`.
  final String code;
  final String message;

  /// Seconds to wait before trying again, for `rate_limited`.
  final int? retryAfter;

  bool get isNetwork => status == 0;
  bool get isUnauthorized => status == 401;

  @override
  String toString() => 'ApiException($status $code: $message)';
}
