import '../../sessions/data/session_repository.dart';
import '../models/notification_item.dart';
import 'dashboard_repository.dart';

/// Derives the notifications list client-side from live data — the dashboard
/// payload (latest reading, insight) and the recent sessions list. There is no
/// backend notifications endpoint; every item here is computed from real
/// stored readings, never canned.
class NotificationsSource {
  NotificationsSource._();
  static final NotificationsSource instance = NotificationsSource._();

  Future<List<NotificationItem>> load() async {
    final dashboard = await DashboardRepository.instance.fetch();
    final sessions = await SessionRepository.instance.list(limit: 5);
    return derive(dashboard, sessions, DateTime.now());
  }

  /// Pure derivation from already-fetched data (unit-testable, no network).
  static List<NotificationItem> derive(
    DashboardData dashboard,
    List<SessionData> sessions,
    DateTime now,
  ) {
    final items = <NotificationItem>[];
    final vitals = dashboard.latestVitals;

    if (vitals.stressCategory == 'High') {
      items.add(
        NotificationItem(
          id: 'stress-${vitals.measuredAt?.toIso8601String() ?? 'latest'}',
          kind: NotificationKind.insight,
          title: 'Elevated Stress Detected',
          message: dashboard.insight,
          time: _relative(vitals.measuredAt, now),
          recommendationId: 'rec-stress',
        ),
      );
    } else if (!vitals.isEmpty) {
      items.add(
        NotificationItem(
          id: 'sync-${vitals.measuredAt?.toIso8601String() ?? 'latest'}',
          kind: NotificationKind.sync,
          title: 'Vitals Updated',
          message: 'Your latest reading has been recorded.',
          time: _relative(vitals.measuredAt, now),
        ),
      );
    }

    final completed = sessions.where((s) => s.endTime != null);
    if (completed.isNotEmpty) {
      final latest = completed.first;
      final improved =
          latest.postStress != null && latest.postStress! < latest.preStress;
      items.add(
        NotificationItem(
          id: 'session-${latest.sessionId}',
          kind: NotificationKind.achievement,
          title: 'Session Complete',
          message: improved
              ? 'Nice work — your stress dropped over your last session.'
              : 'You finished a wellness session. Every check-in counts.',
          time: _relative(latest.endTime, now),
        ),
      );
    }

    return items;
  }

  static String _relative(DateTime? t, DateTime now) {
    if (t == null) return '';
    final diff = now.difference(t.toLocal());
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 2) return 'Yesterday';
    return '${diff.inDays}d ago';
  }
}
