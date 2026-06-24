/// A connected wearable device (mock).
class WearableDevice {
  const WearableDevice({
    required this.name,
    required this.model,
    required this.emoji,
    required this.battery,
    required this.lastSync,
    required this.connected,
  });

  final String name;
  final String model;
  final String emoji;
  final int battery;
  final String lastSync;
  final bool connected;

  WearableDevice copyWith({String? lastSync, bool? connected}) {
    return WearableDevice(
      name: name,
      model: model,
      emoji: emoji,
      battery: battery,
      lastSync: lastSync ?? this.lastSync,
      connected: connected ?? this.connected,
    );
  }
}
