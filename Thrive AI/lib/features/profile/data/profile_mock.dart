import '../../../core/theme/app_colors.dart';
import '../models/user_profile.dart';
import '../models/wearable_device.dart';
import '../models/wellness_ring_data.dart';

/// Static profile data for the demo user (Sarah Chen).
abstract final class ProfileMock {
  static const UserProfile user = UserProfile(
    name: 'Sarah Chen',
    patientId: '#TH-20481',
    emoji: '👩',
    email: 'sarah.chen@email.com',
    phone: '+1 (555) 019-2834',
    age: 29,
    gender: 'Female',
    bloodType: 'O+',
    height: '168 cm',
    weight: '61 kg',
  );

  static const List<WellnessRingData> rings = [
    WellnessRingData(label: 'Mental', value: 80, color: AppColors.teal),
    WellnessRingData(label: 'Stress', value: 64, color: AppColors.warning),
    WellnessRingData(label: 'Sleep', value: 75, color: AppColors.slate),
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
