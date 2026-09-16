import '../../dashboard/data/dashboard_repository.dart';
import '../../sessions/data/session_repository.dart';
import '../models/trend_point.dart';

export '../../dashboard/data/dashboard_repository.dart' show DailyStress;
export '../../sessions/data/session_repository.dart' show SessionData;

/// Number of trailing weekly buckets shown for the "1M" and "3M" periods.
/// Real, not mock: each bucket averages the stress of sessions whose
/// start_time falls in that week (see [AnalyticsRepository._weeklyBuckets]).
const int _kMonthBucketWeeks = 4;
const int _kQuarterBucketWeeks = 13;

/// Analytics is derived entirely from existing endpoints — the dashboard's
/// 7-day stress series plus the user's session history — so no new backend
/// endpoint is needed.
class AnalyticsData {
  const AnalyticsData({
    required this.weeklySeries,
    required this.sessions,
    this.monthlyStressSeries,
    this.quarterlyStressSeries,
  });

  final List<DailyStress> weeklySeries;
  final List<SessionData> sessions;

  /// Real weekly-bucketed stress series for the "1M"/"3M" periods, derived
  /// from session history. Null (not empty) when there isn't enough session
  /// history to fill a single bucket — the screen falls back to the
  /// demo-badged mock series in that case.
  final List<TrendPoint>? monthlyStressSeries;
  final List<TrendPoint>? quarterlyStressSeries;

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
    // 100 is the backend's max page size (Query(..., le=100)) — as much
    // history as a single request can give the quarter (13-week) bucketing.
    final sessions = await SessionRepository.instance.list(limit: 100);
    return AnalyticsData(
      weeklySeries: dashboard.weeklySeries,
      sessions: sessions,
      monthlyStressSeries: _weeklyBuckets(sessions, _kMonthBucketWeeks),
      quarterlyStressSeries: _weeklyBuckets(sessions, _kQuarterBucketWeeks),
    );
  }

  /// Buckets `sessions` into `weeks` trailing weekly buckets (oldest first,
  /// labelled W1..Wn), averaging each session's representative stress
  /// (mean of pre/post when the session ended, else just pre_stress). Empty
  /// buckets are omitted rather than shown as zero. Returns null when no
  /// session falls in the window at all, so the caller can fall back to mock
  /// data instead of rendering a flat/empty real chart.
  static List<TrendPoint>? _weeklyBuckets(List<SessionData> sessions, int weeks) {
    final today = DateTime.now();
    final windowStart = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: weeks * 7 - 1));

    final sums = List<double>.filled(weeks, 0);
    final counts = List<int>.filled(weeks, 0);
    for (final s in sessions) {
      final day = DateTime(s.startTime.year, s.startTime.month, s.startTime.day);
      if (day.isBefore(windowStart)) continue;
      final bucket = day.difference(windowStart).inDays ~/ 7;
      if (bucket < 0 || bucket >= weeks) continue;
      final stress = s.postStress != null
          ? (s.preStress + s.postStress!) / 2
          : s.preStress;
      sums[bucket] += stress;
      counts[bucket] += 1;
    }

    if (!counts.any((c) => c > 0)) return null;
    return [
      for (var i = 0; i < weeks; i++)
        if (counts[i] > 0)
          TrendPoint(
            label: 'W${i + 1}',
            value: (sums[i] / counts[i]).clamp(0.0, 1.0) * 100,
          ),
    ];
  }
}
