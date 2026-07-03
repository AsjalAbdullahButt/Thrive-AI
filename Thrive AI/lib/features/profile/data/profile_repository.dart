import '../../../core/network/api_client.dart';

/// The authenticated user's real account fields. Mirrors the backend `UserOut`.
/// (Avatar/static UI bits stay in `ProfileStatic` — intentional local content.)
class ProfileData {
  const ProfileData({
    required this.userId,
    required this.name,
    required this.email,
    this.dateOfBirth,
    this.gender,
    this.createdAt,
    this.lastLogin,
  });

  final String userId;
  final String name;
  final String email;
  final DateTime? dateOfBirth;
  final String? gender;
  final DateTime? createdAt;
  final DateTime? lastLogin;

  factory ProfileData.fromJson(Map<String, dynamic> json) => ProfileData(
    userId: (json['user_id'] ?? '').toString(),
    name: (json['name'] ?? '').toString(),
    email: (json['email'] ?? '').toString(),
    dateOfBirth: DateTime.tryParse((json['date_of_birth'] ?? '').toString()),
    gender: json['gender']?.toString(),
    createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
    lastLogin: DateTime.tryParse((json['last_login'] ?? '').toString()),
  );
}

/// Live source for the signed-in user's profile (`GET /auth/me`).
class ProfileRepository {
  ProfileRepository._();
  static final ProfileRepository instance = ProfileRepository._();

  Future<ProfileData> me() async {
    final data = await ApiClient.instance.getJsonCached('/auth/me');
    return ProfileData.fromJson(data);
  }
}
