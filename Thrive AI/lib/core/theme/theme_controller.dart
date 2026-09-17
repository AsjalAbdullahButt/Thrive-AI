import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// App-wide theme mode (flaw: no dark mode). A [ChangeNotifier] singleton,
/// same pattern as [ConnectivityService], so [ThriveApp] and the settings
/// toggle can share one source of truth. Persisted via the same secure
/// storage dependency [TokenStorage] already uses — no new package.
class ThemeController extends ChangeNotifier {
  ThemeController._([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static final ThemeController instance = ThemeController._();

  final FlutterSecureStorage _storage;
  static const _kMode = 'thrive_theme_mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  Future<void> load() async {
    try {
      final raw = await _storage.read(key: _kMode);
      final loaded = ThemeMode.values.firstWhere(
        (m) => m.name == raw,
        orElse: () => ThemeMode.system,
      );
      if (loaded != _mode) {
        _mode = loaded;
        notifyListeners();
      }
    } catch (_) {
      // Secure storage unavailable (e.g. some test hosts) — keep default.
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    notifyListeners();
    try {
      await _storage.write(key: _kMode, value: mode.name);
    } catch (_) {
      // Non-fatal: the mode still applies for this session.
    }
  }
}

/// Forces every already-built descendant element of [context] to re-run its
/// build() method.
///
/// [AppColors] resolves brightness via a plain static getter, not Flutter's
/// InheritedWidget dependency system, so an ordinary ancestor `setState()`
/// only guarantees a rebuild of that ancestor itself — Flutter's
/// identical-widget optimization (the reason `const` constructors help
/// performance) skips re-invoking `build()` on already-mounted subtrees
/// below it, e.g. a screen already pushed onto the Navigator. Call this
/// after [ThemeController] changes so those screens pick up the new colors
/// too, instead of only updating on their next natural rebuild.
/// `markNeedsBuild()` bypasses that optimization: it dirties each element
/// directly rather than relying on parent-vs-child widget diffing.
void forceFullRebuild(BuildContext context) {
  void markDirty(Element element) {
    element.markNeedsBuild();
    element.visitChildren(markDirty);
  }

  (context as Element).visitChildren(markDirty);
}
