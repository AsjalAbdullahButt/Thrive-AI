/// The category of a notification, used to pick its icon and accent color.
enum NotificationKind { insight, reminder, sync, achievement }

/// A single notification list entry.
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.time,
    this.recommendationId,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String message;
  final String time;

  /// When present, tapping the notification opens this recommendation.
  final String? recommendationId;

  bool get isActionable => recommendationId != null;
}
