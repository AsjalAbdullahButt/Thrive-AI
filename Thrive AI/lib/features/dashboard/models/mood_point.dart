/// A single bar in the weekly / monthly mood chart.
class MoodPoint {
  const MoodPoint({
    required this.label,
    required this.value,
    required this.emoji,
  });

  final String label;

  /// Normalized height fraction, 0–1.
  final double value;
  final String emoji;
}
