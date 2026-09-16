import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'app_config.dart';

/// A debug-only runtime override for [AppConfig.apiBaseUrl], persisted in the
/// platform secure store. Lets a tester point a physical device at a
/// different backend host (e.g. a LAN IP) without a --dart-define rebuild.
///
/// [load] must be awaited once at app startup, before [ApiClient] is first
/// constructed, so its initial `baseUrl` reflects any saved override.
class ApiBaseUrlOverride {
  ApiBaseUrlOverride._([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static final ApiBaseUrlOverride instance = ApiBaseUrlOverride._();

  final FlutterSecureStorage _storage;
  static const _kKey = 'thrive_api_base_url_override';

  String? _override;

  /// The effective base URL: the persisted override if one is set, otherwise
  /// [AppConfig.apiBaseUrl].
  String get apiBaseUrl {
    final override = _override;
    return (override != null && override.isNotEmpty)
        ? override
        : AppConfig.apiBaseUrl;
  }

  Future<void> load() async {
    try {
      _override = await _storage.read(key: _kKey);
    } catch (_) {
      _override = null; // secure storage unavailable -> fall back to default
    }
  }

  /// Persists [url] as the override, or clears it when null/blank (reverting
  /// to [AppConfig.apiBaseUrl]).
  Future<void> setApiBaseUrl(String? url) async {
    final trimmed = url?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _override = null;
      await _storage.delete(key: _kKey);
      return;
    }
    _override = trimmed;
    await _storage.write(key: _kKey, value: trimmed);
  }
}
