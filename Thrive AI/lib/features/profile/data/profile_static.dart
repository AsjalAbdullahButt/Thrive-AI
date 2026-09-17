import '../../../core/theme/app_colors.dart';
import '../models/wearable_device.dart';
import '../models/wellness_ring_data.dart';

/// Intentional static UI content — NOT fake API data. Live account fields
/// (name, email, gender, date of birth) come from `GET /auth/me` via
/// `ProfileRepository`; the values here are the UI bits with no backend
/// source yet: avatar emoji, the wellness-overview rings, the demo wearable
/// card, and the personal-details rows (phone / blood type / height / weight).
abstract final class ProfileStatic {
  static const String avatarEmoji = '👩';

  // Personal-details rows with no backend source (see PersonalDetailsScreen
  // doc comment) — placeholders until the backend models them.
  static const String phone = '—';
  static const String bloodType = '—';
  static const String height = '—';
  static const String weight = '—';

  static List<WellnessRingData> get rings => [
    const WellnessRingData(label: 'Mental', value: 80, color: AppColors.teal),
    WellnessRingData(label: 'Stress', value: 64, color: AppColors.warning),
    const WellnessRingData(label: 'Sleep', value: 75, color: AppColors.slate),
  ];

  static const WearableDevice device = WearableDevice(
    name: 'Apple Watch',
    model: 'Series 9',
    emoji: '⌚',
    battery: 82,
    lastSync: '2 min ago',
    connected: true,
  );
}
