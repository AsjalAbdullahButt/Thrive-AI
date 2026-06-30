/// Compile-time configuration. Override at run/build time with --dart-define,
/// e.g. `flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000`.
abstract final class AppConfig {
  /// Backend base URL. The default targets the FastAPI dev server as seen from
  /// the Android emulator (`10.0.2.2` is the host machine's loopback alias).
  /// For a physical device, pass your machine's LAN IP via --dart-define.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  /// Network timeouts (seconds). Chat/LLM calls can be slow, so keep generous.
  static const int connectTimeoutSeconds = 15;
  static const int receiveTimeoutSeconds = 45;
}
