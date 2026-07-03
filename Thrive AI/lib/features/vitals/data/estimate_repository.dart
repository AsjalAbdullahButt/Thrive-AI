import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../sessions/data/session_repository.dart';

export '../../sessions/data/session_repository.dart'
    show SessionData, SessionDetail;

/// One model inference returned by POST /physiological/estimate.
/// Mirrors the backend `EstimateResponse` schema.
class EstimateResult {
  const EstimateResult({
    required this.readingId,
    required this.estimatedStress,
    required this.stressCategory,
    required this.stressState,
    required this.confidence,
    required this.probabilities,
  });

  final String readingId;
  final double estimatedStress;
  final String stressCategory;
  final String stressState; // calm | stressed | amused
  final double confidence;
  final Map<String, double> probabilities;

  factory EstimateResult.fromJson(Map<String, dynamic> json) => EstimateResult(
    readingId: (json['reading_id'] ?? '').toString(),
    estimatedStress: (json['estimated_stress'] as num?)?.toDouble() ?? 0,
    stressCategory: (json['stress_category'] ?? '').toString(),
    stressState: (json['stress_state'] ?? 'unknown').toString(),
    confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
    probabilities:
        ((json['probabilities'] as Map?) ?? const {}).map(
          (k, v) => MapEntry(k.toString(), (v as num?)?.toDouble() ?? 0),
        ),
  );
}

/// Runs the real ML estimate path: start a session, submit feature windows to
/// the model, and end the session. The 8-feature contract is fetched live from
/// the backend and asserted against the local feature set, so the app stays in
/// sync with the artifact (the order is never hardcoded as the source of truth).
class EstimateRepository {
  EstimateRepository._();
  static final EstimateRepository instance = EstimateRepository._();

  List<String>? _contract;

  /// The model's resolved feature names, fetched once from the backend.
  Future<List<String>> featureContract() async {
    if (_contract != null) return _contract!;
    final data = await ApiClient.instance.getJson(
      '/physiological/feature-contract',
    );
    final feats = ((data['features'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    _contract = feats;
    return feats;
  }

  Future<SessionData> startSession() => SessionRepository.instance.start();

  /// Submit one feature window. Asserts the provided features match the live
  /// model contract before calling /physiological/estimate.
  Future<EstimateResult> submitReading(
    String sessionId,
    Map<String, double> features,
  ) async {
    final contract = await featureContract();
    if (!_sameKeys(features.keys.toSet(), contract.toSet())) {
      throw ApiException(
        'Local feature set ${features.keys.toList()..sort()} does not match '
        'the model contract ${contract.toList()..sort()}.',
      );
    }
    final data = await ApiClient.instance.postJson(
      '/physiological/estimate',
      data: {
        'session_id': sessionId,
        'hr_value': features['mean_hr'],
        'gsr_value': features['mean_scl'],
        'hrv_rmssd': features['rmssd'],
        'hrv_sdnn': features['sdnn'],
        'features': features,
      },
    );
    // A new reading changes the dashboard aggregates and this session's
    // readings list — drop their cached copies.
    ApiClient.instance
      ..invalidate('/dashboard')
      ..invalidate('/physiological/sessions/$sessionId/readings');
    return EstimateResult.fromJson(data);
  }

  Future<SessionDetail> endSession(String sessionId) =>
      SessionRepository.instance.end(sessionId);

  bool _sameKeys(Set<String> a, Set<String> b) =>
      a.length == b.length && a.containsAll(b);
}
