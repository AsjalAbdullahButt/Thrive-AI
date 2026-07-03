import '../../../shared/models/recommendation.dart';

/// Intentional local content — NOT fake API data. These are static, clinically
/// generic wellness tips (breathing, sleep, mindfulness) referenced by the
/// dashboard insight card, derived notifications and the chat assistant. The
/// *live*, model-grounded insight text comes from `GET /dashboard` (built by
/// `backend/app/services/insights.py`) and is rendered on the dashboard card
/// that deep-links into these tips.
abstract final class RecommendationsStatic {
  static const Recommendation stress = Recommendation(
    id: 'rec-stress',
    emoji: '😌',
    title: 'Calm Your Nervous System',
    subtitle: 'Recommended for elevated stress',
    category: 'Stress',
    what:
        'Take 5 minutes for a guided box-breathing exercise to bring your '
        'heart rate and stress response back to baseline.',
    why:
        'Your HRV dropped and resting heart rate rose over the last few hours, '
        'a pattern linked to elevated stress. Slow, paced breathing activates '
        'the parasympathetic system and reverses it.',
    steps: [
      'Find a quiet, comfortable place to sit.',
      'Breathe in through your nose for 4 seconds.',
      'Hold your breath gently for 4 seconds.',
      'Exhale slowly through your mouth for 4 seconds.',
      'Repeat the cycle for 5 minutes.',
    ],
    ctaLabel: 'Start Breathing Exercise',
  );

  static const Recommendation sleep = Recommendation(
    id: 'rec-sleep',
    emoji: '🌙',
    title: 'Wind Down for Better Sleep',
    subtitle: 'Recommended for sleep consistency',
    category: 'Sleep',
    what:
        'Begin a calming wind-down routine 45 minutes before bed and keep a '
        'consistent sleep schedule this week.',
    why:
        'Your sleep duration has varied night to night. A steady routine helps '
        'regulate your circadian rhythm and improves deep sleep.',
    steps: [
      'Dim the lights and put screens away.',
      'Do 5 minutes of slow breathing or light stretching.',
      'Keep your room cool and dark.',
      'Go to bed at the same time each night.',
    ],
    ctaLabel: 'Start Breathing Exercise',
  );

  static const Recommendation movement = Recommendation(
    id: 'rec-movement',
    emoji: '🧘',
    title: 'Take a Mindful Break',
    subtitle: 'Recommended to reset focus',
    category: 'Mindfulness',
    what:
        'Step away for a short mindful movement break to release tension and '
        'refocus your attention.',
    why:
        'Long stretches of focus raise stress markers. Brief movement breaks '
        'restore HRV and improve concentration.',
    steps: [
      'Stand up and roll your shoulders back.',
      'Take 5 deep, slow breaths.',
      'Stretch your neck gently side to side.',
      'Return with a single clear intention.',
    ],
    ctaLabel: 'Start Breathing Exercise',
  );

  static const List<Recommendation> all = [stress, sleep, movement];

  static Recommendation byId(String id) =>
      all.firstWhere((r) => r.id == id, orElse: () => stress);
}
