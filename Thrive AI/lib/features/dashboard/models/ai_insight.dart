/// Severity of an AI insight, mapped to a color in the UI layer.
enum InsightLevel { calm, watch, alert }

/// A surfaced AI insight that links to a recommendation.
class AiInsight {
  const AiInsight({
    required this.emoji,
    required this.title,
    required this.message,
    required this.level,
    required this.recommendationId,
  });

  final String emoji;
  final String title;
  final String message;
  final InsightLevel level;
  final String recommendationId;
}
