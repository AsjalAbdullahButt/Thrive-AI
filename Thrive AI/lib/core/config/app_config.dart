/// Compile-time configuration. Override at run/build time with --dart-define,
/// e.g. `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000`.
abstract final class AppConfig {
  /// Backend base URL. The default targets the FastAPI dev server as seen from
  /// the Android emulator (`10.0.2.2` is the host machine's loopback alias).
  /// For a physical device, pass your machine's LAN IP via --dart-define.
  static String get apiBaseUrl {
    assert(_apiBaseUrl.isNotEmpty, 'API_BASE_URL must not be empty');
    return _apiBaseUrl;
  }

  static const String _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Network timeouts (seconds). Chat/LLM calls can be slow, so keep generous.
  static const int connectTimeoutSeconds = 15;
  static const int receiveTimeoutSeconds = 45;

  /// Google **Web** OAuth client ID (see README → "Enable Google Sign-In"). Passed to
  /// google_sign_in as `serverClientId` so the returned ID token's audience is
  /// this id — which the backend verifies against. Empty => Google sign-in is
  /// treated as not configured (a clean, themed error, never a crash).
  /// Provide via: --dart-define=GOOGLE_WEB_CLIENT_ID=xxxxx.apps.googleusercontent.com
  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );

  /// Sentry DSN for client-side crash reporting (mirrors the backend's
  /// SENTRY_DSN gating — see backend/app/observability.py). Empty => crash
  /// reporting stays a local no-op (debugPrint only).
  /// Provide via: --dart-define=SENTRY_DSN=https://xxxxx@sentry.io/xxxxx
  static const String sentryDsn = String.fromEnvironment(
    'SENTRY_DSN',
    defaultValue: '',
  );
}
