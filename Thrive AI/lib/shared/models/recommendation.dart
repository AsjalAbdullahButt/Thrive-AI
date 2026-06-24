/// A wellness recommendation surfaced by the AI insight engine.
class Recommendation {
  const Recommendation({
    required this.id,
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.what,
    required this.why,
    required this.steps,
    required this.ctaLabel,
  });

  final String id;
  final String emoji;
  final String title;
  final String subtitle;
  final String category;
  final String what;
  final String why;
  final List<String> steps;
  final String ctaLabel;
}
