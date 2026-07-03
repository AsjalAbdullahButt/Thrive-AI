import '../../../core/network/api_client.dart';

/// Latest physiological reading slice from the dashboard payload.
/// Mirrors the backend `LatestVitals` schema.
class LatestVitals {
  const LatestVitals({
    this.hrValue,
    this.hrvRmssd,
    this.estimatedStress,
    this.stressCategory,
    this.measuredAt,
  });

  final double? hrValue;
  final double? hrvRmssd;
  final double? estimatedStress;
  final String? stressCategory;
  final DateTime? measuredAt;

  bool get isEmpty => measuredAt == null && hrValue == null;

  factory LatestVitals.fromJson(Map<String, dynamic> json) => LatestVitals(
    hrValue: (json['hr_value'] as num?)?.toDouble(),
    hrvRmssd: (json['hrv_rmssd'] as num?)?.toDouble(),
    estimatedStress: (json['estimated_stress'] as num?)?.toDouble(),
    stressCategory: json['stress_category']?.toString(),
    measuredAt: DateTime.tryParse((json['measured_at'] ?? '').toString()),
  );
}

/// One day's average stress in the 7-day series. Mirrors `DailyStress`.
class DailyStress {
  const DailyStress({
    required this.day,
    this.avgStress,
    this.readingCount = 0,
  });

  final DateTime day;
  final double? avgStress;
  final int readingCount;

  factory DailyStress.fromJson(Map<String, dynamic> json) => DailyStress(
    day: DateTime.tryParse((json['day'] ?? '').toString()) ?? DateTime.now(),
    avgStress: (json['avg_stress'] as num?)?.toDouble(),
    readingCount: (json['reading_count'] as num?)?.toInt() ?? 0,
  );
}

/// The aggregated dashboard payload. Mirrors the backend `DashboardOut` schema.
class DashboardData {
  const DashboardData({
    required this.hasData,
    required this.insight,
    required this.latestVitals,
    required this.weeklySeries,
    this.wellnessScore,
    this.moodTag,
  });

  final bool hasData;
  final int? wellnessScore; // 0-100; null when no data
  final String? moodTag;
  final String insight;
  final LatestVitals latestVitals;
  final List<DailyStress> weeklySeries;

  factory DashboardData.fromJson(Map<String, dynamic> json) => DashboardData(
    hasData: json['has_data'] == true,
    wellnessScore: (json['wellness_score'] as num?)?.toInt(),
    moodTag: json['mood_tag']?.toString(),
    insight: (json['insight'] ?? '').toString(),
    latestVitals: LatestVitals.fromJson(
      (json['latest_vitals'] as Map?)?.cast<String, dynamic>() ?? const {},
    ),
    weeklySeries: ((json['weekly_series'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => DailyStress.fromJson(e.cast<String, dynamic>()))
        .toList(),
  );
}

/// Live source for the dashboard. Singleton, mirrors the `ChatRepository`
/// pattern: one method, typed model, lets [ApiException] propagate to the UI.
class DashboardRepository {
  DashboardRepository._();
  static final DashboardRepository instance = DashboardRepository._();

  Future<DashboardData> fetch() async {
    final data = await ApiClient.instance.getJsonCached('/dashboard');
    return DashboardData.fromJson(data);
  }
}
