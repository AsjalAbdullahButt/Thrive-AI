/// A typed, user-safe error surfaced by [ApiClient]. The [message] is always
/// safe to show in a snackbar/inline error; raw provider details never leak.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  /// Human-readable, on-theme message for the UI.
  final String message;

  /// HTTP status code when the failure came from a server response.
  final int? statusCode;

  /// True when the server rejected the request body (FastAPI 422 / 400).
  bool get isValidation => statusCode == 422 || statusCode == 400;

  @override
  String toString() => 'ApiException(${statusCode ?? '-'}): $message';
}
