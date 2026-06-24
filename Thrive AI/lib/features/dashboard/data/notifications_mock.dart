import '../models/notification_item.dart';

/// Static notifications for the demo user.
abstract final class NotificationsMock {
  static const List<NotificationItem> all = [
    NotificationItem(
      id: 'n1',
      kind: NotificationKind.insight,
      title: 'Elevated Stress Detected',
      message: 'Your stress levels are higher than usual. Tap to see a tip.',
      time: '5m ago',
      recommendationId: 'rec-stress',
    ),
    NotificationItem(
      id: 'n2',
      kind: NotificationKind.reminder,
      title: 'Medication Reminder',
      message: 'Time to take your Sertraline (50mg).',
      time: '1h ago',
    ),
    NotificationItem(
      id: 'n3',
      kind: NotificationKind.sync,
      title: 'Apple Watch Synced',
      message: 'Your latest vitals are up to date.',
      time: '2h ago',
    ),
    NotificationItem(
      id: 'n4',
      kind: NotificationKind.achievement,
      title: '7-Day Streak!',
      message: "You've logged your mood 7 days in a row. Keep it up!",
      time: 'Yesterday',
    ),
  ];
}
