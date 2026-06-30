import '../../../core/network/api_client.dart';

/// Talks to the backend password-reset endpoints (Phase 11):
/// forgot-password -> verify-otp (returns a reset token) -> reset-password.
/// Every method lets [ApiException] propagate so the screen shows a clean error.
class PasswordResetService {
  PasswordResetService._();
  static final PasswordResetService instance = PasswordResetService._();

  /// Request a verification code. The response is intentionally generic, so this
  /// completes regardless of whether the email is registered.
  Future<void> requestCode(String email) {
    return ApiClient.instance.postJson(
      '/auth/forgot-password',
      data: {'email': email.trim()},
    );
  }

  /// Verify the OTP; returns a short-lived reset token. Throws on a bad code.
  Future<String> verifyOtp(String email, String code) async {
    final data = await ApiClient.instance.postJson(
      '/auth/verify-otp',
      data: {'email': email.trim(), 'code': code.trim()},
    );
    return (data['reset_token'] ?? '').toString();
  }

  /// Set the new password using a verified reset token.
  Future<void> resetPassword(String resetToken, String newPassword) {
    return ApiClient.instance.postJson(
      '/auth/reset-password',
      data: {'reset_token': resetToken, 'new_password': newPassword},
    );
  }
}
