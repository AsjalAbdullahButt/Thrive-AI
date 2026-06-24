/// A single labelled data point in an analytics trend series.
class TrendPoint {
  const TrendPoint({required this.label, required this.value});

  final String label;
  final double value;
}
