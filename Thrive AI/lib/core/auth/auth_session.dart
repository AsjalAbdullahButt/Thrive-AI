import 'package:flutter/foundation.dart';

import 'auth_user.dart';
import 'token_storage.dart';

/// App-wide authentication state. A [ChangeNotifier] singleton (no extra state
/// library) holding the JWT + user, backed by the secure store.
///
/// - [restore] is called once at startup (Splash) to rehydrate a saved session.
/// - [signIn] persists a freshly issued token+user (the network call that
///   obtains them lives in the auth service, Phase 3).
/// - [signOut] clears everything and notifies listeners.
class AuthSession extends ChangeNotifier {
  AuthSession._(this._storage);

  static final AuthSession instance = AuthSession._(TokenStorage());

  final TokenStorage _storage;

  String? _token;
  AuthUser? _user;
  bool _restored = false;
  String? _expiredReason;

  String? get token => _token;
  AuthUser? get user => _user;
  bool get isLoggedIn => _token != null;
  bool get isRestored => _restored;

  /// One-shot reason set when an expired/revoked token forced a sign-out, so the
  /// next screen can show a themed notice instead of a silent bounce (flaw #13).
  /// Reading it via [consumeExpiredReason] clears it.
  String? consumeExpiredReason() {
    final reason = _expiredReason;
    _expiredReason = null;
    return reason;
  }

  /// Rehydrate a saved session from secure storage. Safe to call more than once.
  /// Any storage failure (e.g. keystore unavailable, or no plugin in tests) is
  /// treated as "logged out" rather than crashing startup.
  Future<void> restore() async {
    try {
      _token = await _storage.readToken();
      _user = _token == null ? null : await _storage.readUser();
    } catch (_) {
      _token = null;
      _user = null;
    }
    _restored = true;
    notifyListeners();
  }

  /// Persist a newly issued session and notify listeners.
  Future<void> signIn({required String token, required AuthUser user}) async {
    _token = token;
    _user = user;
    await _storage.writeSession(token, user);
    notifyListeners();
  }

  /// Clear the session (logout, or a 401 from an expired token). When [expired]
  /// is true, records a one-shot reason for the next screen to surface.
  Future<void> signOut({bool expired = false}) async {
    _token = null;
    _user = null;
    if (expired) {
      _expiredReason = 'Your session expired — please sign in again.';
    }
    await _storage.clear();
    notifyListeners();
  }
}
