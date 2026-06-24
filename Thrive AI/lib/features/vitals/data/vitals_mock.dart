import '../../../shared/models/vital_sign.dart';

/// Hardcoded vital-sign data shared by the dashboard, the vitals tab and the
/// reusable vital detail screen.
abstract final class VitalsMock {
  static const VitalSign heartRate = VitalSign(
    type: VitalType.heartRate,
    emoji: '❤️',
    title: 'Heart Rate',
    value: 72,
    unit: 'bpm',
    status: VitalStatus.normal,
    statusLabel: 'Normal',
    normalLow: 60,
    normalHigh: 100,
    note: 'Your resting heart rate is within a healthy range for your age.',
    recent: [
      VitalReading(label: 'Now', value: 72),
      VitalReading(label: '1h ago', value: 75),
      VitalReading(label: '3h ago', value: 68),
      VitalReading(label: '6h ago', value: 70),
    ],
    series7d: [70, 73, 69, 75, 71, 68, 72],
    series1m: [71, 72, 70, 73, 69, 74, 71, 72],
    series3m: [72, 71, 73, 70, 72, 71, 72, 73, 70, 72, 71, 72],
  );

  static const VitalSign sleep = VitalSign(
    type: VitalType.sleep,
    emoji: '🌙',
    title: 'Sleep',
    value: 7.2,
    unit: 'h',
    status: VitalStatus.optimal,
    statusLabel: 'Optimal',
    normalLow: 7,
    normalHigh: 9,
    note: 'You are getting restorative sleep most nights. Keep it consistent.',
    recent: [
      VitalReading(label: 'Last night', value: 7.2),
      VitalReading(label: '2 nights', value: 6.8),
      VitalReading(label: '3 nights', value: 7.5),
      VitalReading(label: '4 nights', value: 7.0),
    ],
    series7d: [6.8, 7.2, 7.5, 6.5, 7.0, 8.1, 7.2],
    series1m: [7.0, 7.2, 6.9, 7.4, 7.1, 6.7, 7.3, 7.2],
    series3m: [7.1, 7.0, 7.3, 6.9, 7.2, 7.4, 7.0, 7.1, 7.2, 6.8, 7.3, 7.2],
  );

  static const VitalSign hrv = VitalSign(
    type: VitalType.hrv,
    emoji: '🧘',
    title: 'HRV',
    value: 42,
    unit: 'ms',
    status: VitalStatus.watch,
    statusLabel: 'Watch',
    normalLow: 30,
    normalHigh: 60,
    note: 'Heart rate variability dipped slightly — stress may be elevated.',
    recent: [
      VitalReading(label: 'Now', value: 42),
      VitalReading(label: '1h ago', value: 45),
      VitalReading(label: '3h ago', value: 48),
      VitalReading(label: '6h ago', value: 51),
    ],
    series7d: [50, 47, 44, 46, 43, 41, 42],
    series1m: [48, 46, 45, 44, 43, 45, 42, 42],
    series3m: [52, 50, 49, 47, 48, 46, 45, 44, 43, 44, 42, 42],
  );

  static const List<VitalSign> all = [heartRate, sleep, hrv];

  static VitalSign byType(VitalType type) =>
      all.firstWhere((v) => v.type == type);
}
