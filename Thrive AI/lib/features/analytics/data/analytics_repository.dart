import '../../dashboard/data/dashboard_repository.dart';
import '../../sessions/data/session_repository.dart';

export '../../dashboard/data/dashboard_repository.dart' show DailyStress;
export '../../sessions/data/session_repository.dart' show SessionData;

/// Analytics is derived entirely from existing endpoints — the dashboard's
/// 7-day stress series plus the user's session history — so no new backend
/// endpoint is needed.
class AnalyticsData {
  const AnalyticsData({required this.weeklySeries, required this.sessions});

  final List<DailyStress> weeklySeries;
  final List<SessionData> sessions;

  bool get hasData =>
      sessions.isNotEmpty ||
      weeklySeries.any((d) => d.avgStress != null);

  int get sessionCount => sessions.length;

  /// Mean of the days that actually have readings (null when none).
  double? get avgWeeklyStress {
    final present = weeklySeries
        .map((d) => d.avgStress)
        .whereType<double>()
        .toList();
    if (present.isEmpty) return null;
    return present.reduce((a, b) => a + b) / present.length;
  }

  /// Mean stress improvement (pre - post) across completed sessions, where known.
  double? get avgStressDelta {
    final deltas = <double>[];
    for (final s in sessions) {
      if (s.postStress != null) deltas.add(s.preStress - s.postStress!);
    }
    if (deltas.isEmpty) return null;
    return deltas.reduce((a, b) => a + b) / deltas.length;
  }
}

class AnalyticsRepository {
  AnalyticsRepository._();
  static final AnalyticsRepository instance = AnalyticsRepository._();

  Future<AnalyticsData> fetch() async {
    final dashboard = await DashboardRepository.instance.fetch();
    final sessions = await SessionRepository.instance.list(limit: 30);
    return AnalyticsData(
      weeklySeries: dashboard.weeklySeries,
      sessions: sessions,
    );
  }
}
