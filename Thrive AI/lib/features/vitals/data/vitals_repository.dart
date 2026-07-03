import '../../../core/network/api_client.dart';
import '../../dashboard/data/dashboard_repository.dart' show LatestVitals;

export '../../dashboard/data/dashboard_repository.dart' show LatestVitals;

/// A single stored physiological reading. Mirrors the backend `ReadingOut`.
class Reading {
  const Reading({
    required this.readingId,
    required this.sessionId,
    required this.timestamp,
    required this.hrValue,
    required this.gsrValue,
    this.hrvRmssd,
    this.hrvSdnn,
    this.estimatedStress,
    this.stressCategory,
  });

  final String readingId;
  final String sessionId;
  final DateTime timestamp;
  final double hrValue;
  final double gsrValue;
  final double? hrvRmssd;
  final double? hrvSdnn;
  final double? estimatedStress;
  final String? stressCategory;

  factory Reading.fromJson(Map<String, dynamic> json) => Reading(
    readingId: (json['reading_id'] ?? '').toString(),
    sessionId: (json['session_id'] ?? '').toString(),
    timestamp:
        DateTime.tryParse((json['timestamp'] ?? '').toString()) ??
        DateTime.now(),
    hrValue: (json['hr_value'] as num?)?.toDouble() ?? 0,
    gsrValue: (json['gsr_value'] as num?)?.toDouble() ?? 0,
    hrvRmssd: (json['hrv_rmssd'] as num?)?.toDouble(),
    hrvSdnn: (json['hrv_sdnn'] as num?)?.toDouble(),
    estimatedStress: (json['estimated_stress'] as num?)?.toDouble(),
    stressCategory: json['stress_category']?.toString(),
  );
}

/// Live vitals source: a session's readings, plus the latest-reading slice of
/// the dashboard payload (the same [LatestVitals] the dashboard renders).
class VitalsRepository {
  VitalsRepository._();
  static final VitalsRepository instance = VitalsRepository._();

  Future<List<Reading>> readingsForSession(String sessionId) async {
    final rows = await ApiClient.instance.getListCached(
      '/physiological/sessions/$sessionId/readings',
    );
    return rows
        .whereType<Map>()
        .map((e) => Reading.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  /// The latest physiological reading as exposed by `GET /dashboard`.
  Future<LatestVitals> latest() async {
    final data = await ApiClient.instance.getJsonCached('/dashboard');
    return LatestVitals.fromJson(
      (data['latest_vitals'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
  }
}
