import '../models/ai_insight.dart';
import '../models/mood_point.dart';

/// Static dashboard content for the demo user (Sarah Chen).
abstract final class DashboardMock {
  static const String firstName = 'Sarah';
  static const int wellnessScore = 78;

  static const AiInsight insight = AiInsight(
    emoji: '😰',
    title: 'Elevated Stress Detected',
    message:
        'Your HRV dropped and heart rate rose this afternoon. A short breathing '
        'exercise can help bring you back to baseline.',
    level: InsightLevel.watch,
    recommendationId: 'rec-stress',
  );

  static const List<MoodPoint> weeklyMood = [
    MoodPoint(label: 'Mon', value: 0.6, emoji: '🙂'),
    MoodPoint(label: 'Tue', value: 0.8, emoji: '😄'),
    MoodPoint(label: 'Wed', value: 0.5, emoji: '😐'),
    MoodPoint(label: 'Thu', value: 0.7, emoji: '🙂'),
    MoodPoint(label: 'Fri', value: 0.4, emoji: '😟'),
    MoodPoint(label: 'Sat', value: 0.85, emoji: '😄'),
    MoodPoint(label: 'Sun', value: 0.65, emoji: '😌'),
  ];

  static const List<MoodPoint> monthlyMood = [
    MoodPoint(label: 'W1', value: 0.62, emoji: '🙂'),
    MoodPoint(label: 'W2', value: 0.7, emoji: '😄'),
    MoodPoint(label: 'W3', value: 0.55, emoji: '😐'),
    MoodPoint(label: 'W4', value: 0.75, emoji: '😌'),
  ];
}
