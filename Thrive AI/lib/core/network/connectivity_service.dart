import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// App-wide offline awareness (flaw #4). A [ChangeNotifier] singleton so any
/// widget (e.g. the offline banner) can react to connectivity changes.
///
/// Degrades gracefully: if the platform plugin is unavailable (e.g. in tests),
/// the app is treated as online rather than crashing.
class ConnectivityService extends ChangeNotifier {
  ConnectivityService._();
  static final ConnectivityService instance = ConnectivityService._();

  bool _offline = false;
  bool get isOffline => _offline;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _started = false;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      _apply(await Connectivity().checkConnectivity());
      _sub = Connectivity().onConnectivityChanged.listen(_apply);
    } catch (_) {
      _offline = false; // plugin unavailable -> assume online
    }
  }

  void _apply(List<ConnectivityResult> results) {
    final offline =
        results.isEmpty ||
        results.every((r) => r == ConnectivityResult.none);
    if (offline != _offline) {
      _offline = offline;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
