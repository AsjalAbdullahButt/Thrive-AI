import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/auth/auth_session.dart';
import '../../../core/auth/auth_user.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../chat/data/chat_repository.dart';

/// Thrown when the user backs out of the Google sign-in sheet. The UI treats
/// this as a no-op (no error message), distinct from a real failure.
class GoogleSignInCanceled implements Exception {
  const GoogleSignInCanceled();
}

/// Google Sign-In (Google OAuth, **no Firebase**).
///
/// Flow: authenticate on-device with google_sign_in (v7) -> obtain the ID token
/// (audience == our Web client id) -> POST /auth/google -> store the app JWT +
/// user via [AuthSession]. The backend verifies the token; the app never trusts
/// it directly.
class GoogleAuthService {
  GoogleAuthService._();
  static final GoogleAuthService instance = GoogleAuthService._();

  final GoogleSignIn _google = GoogleSignIn.instance;
  bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    // serverClientId == the Web client id, so the ID token's audience matches
    // what the backend verifies against.
    await _google.initialize(serverClientId: AppConfig.googleWebClientId);
    _initialized = true;
  }

  /// Run the interactive Google sign-in, exchange the ID token for an app JWT,
  /// and persist the session.
  ///
  /// Throws [GoogleSignInCanceled] if the user dismisses the sheet, or
  /// [ApiException] (user-safe message) for any other failure.
  Future<AuthUser> signInWithGoogle() async {
    if (AppConfig.googleWebClientId.isEmpty) {
      throw const ApiException(
        'Google sign-in isn’t configured yet. Please try again later.',
      );
    }

    await _ensureInitialized();

    if (!_google.supportsAuthenticate()) {
      throw const ApiException(
        'Google sign-in isn’t supported on this device.',
      );
    }

    final String idToken;
    try {
      final account = await _google.authenticate();
      final token = account.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const ApiException(
          'Google didn’t return a sign-in token. Please try again.',
        );
      }
      idToken = token;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        throw const GoogleSignInCanceled();
      }
      throw const ApiException('Google sign-in failed. Please try again.');
    }

    // Exchange the verified Google token for our own app JWT.
    final data = await ApiClient.instance.postJson(
      '/auth/google',
      data: {'id_token': idToken},
    );

    final accessToken = (data['access_token'] ?? '').toString();
    final refreshToken = (data['refresh_token'] ?? '').toString();
    final userJson = data['user'];
    if (accessToken.isEmpty || userJson is! Map<String, dynamic>) {
      throw const ApiException('Sign-in response was invalid. Please try again.');
    }

    final user = AuthUser.fromJson(userJson);
    await AuthSession.instance.signIn(
      token: accessToken,
      user: user,
      refreshToken: refreshToken.isEmpty ? null : refreshToken,
    );
    return user;
  }

  /// Clear the app session and the Google sign-in state.
  Future<void> signOut() async {
    // Best-effort server-side revocation of both tokens before clearing local
    // state; a network failure must never block signing out on-device.
    try {
      final refresh = AuthSession.instance.refreshToken;
      await ApiClient.instance.postJson(
        '/auth/logout',
        data: {if (refresh != null && refresh.isNotEmpty) 'refresh_token': refresh},
      );
    } catch (_) {
      // Ignore — tokens expire on their own; local sign-out proceeds.
    }
    await AuthSession.instance.signOut();
    ChatRepository.instance.reset();
    try {
      await _ensureInitialized();
      await _google.signOut();
    } catch (_) {
      // Google sign-out is best-effort; the app session is already cleared.
    }
  }
}
