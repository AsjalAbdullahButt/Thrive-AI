/// The authenticated user, as returned by the backend and cached at rest.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.picture,
  });

  final String id;
  final String email;
  final String name;
  final String? picture;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    // Tolerate both the /auth/google `user` shape and the backend's UserOut.
    return AuthUser(
      id: (json['id'] ?? json['user_id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      picture: json['picture']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'name': name,
    'picture': picture,
  };
}
