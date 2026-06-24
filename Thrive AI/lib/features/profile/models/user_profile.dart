/// The signed-in user's profile details (mock).
class UserProfile {
  const UserProfile({
    required this.name,
    required this.patientId,
    required this.emoji,
    required this.email,
    required this.phone,
    required this.age,
    required this.gender,
    required this.bloodType,
    required this.height,
    required this.weight,
  });

  final String name;
  final String patientId;
  final String emoji;
  final String email;
  final String phone;
  final int age;
  final String gender;
  final String bloodType;
  final String height;
  final String weight;
}
