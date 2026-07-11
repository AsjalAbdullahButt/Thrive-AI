import '../../../core/auth/auth_session.dart';
import '../../../core/auth/auth_user.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';

/// Email / password auth (register + login) against the backend's
/// `/auth/register` and `/auth/login` routes.
///
/// Mirrors [GoogleAuthService]'s pattern: exchange credentials for the app
/// JWT, then store the session via [AuthSession.instance.signIn]. Every
/// method lets [ApiException] propagate so the screen shows the real backend
/// error (e.g. "Invalid email or password", "Email already registered").
class EmailAuthService {
  EmailAuthService._();
  static final EmailAuthService instance = EmailAuthService._();

  /// POST /auth/login -> app JWT + user, persisted via [AuthSession].
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    final data = await ApiClient.instance.postJson(
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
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

  /// POST /auth/register, then chain a login. `/auth/register` returns the
  /// created `UserOut` with no token, so the caller isn't authenticated until
  /// the subsequent `/auth/login` call succeeds.
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    DateTime? dateOfBirth,
    String? gender,
  }) async {
    await ApiClient.instance.postJson(
      '/auth/register',
      data: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        if (dateOfBirth != null) 'date_of_birth': _isoDate(dateOfBirth),
        if (gender != null && gender.isNotEmpty) 'gender': gender,
      },
    );
    return login(email: email, password: password);
  }

  String _isoDate(DateTime d) {
    String pad2(int n) => n.toString().padLeft(2, '0');
    return '${d.year.toString().padLeft(4, '0')}-${pad2(d.month)}-${pad2(d.day)}';
  }
}
