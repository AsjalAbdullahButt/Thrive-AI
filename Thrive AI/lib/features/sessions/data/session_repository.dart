import '../../../core/network/api_client.dart';

/// A wellness session. Mirrors the backend `SessionOut` schema.
class SessionData {
  const SessionData({
    required this.sessionId,
    required this.userId,
    required this.startTime,
    this.endTime,
    this.preStress = 0,
    this.postStress,
    this.pssPreScore,
    this.pssPostScore,
    this.moodTag,
  });

  final String sessionId;
  final String userId;
  final DateTime startTime;
  final DateTime? endTime;
  final double preStress;
  final double? postStress;
  final int? pssPreScore;
  final int? pssPostScore;
  final String? moodTag;

  bool get isOpen => endTime == null;

  factory SessionData.fromJson(Map<String, dynamic> json) => SessionData(
    sessionId: (json['session_id'] ?? '').toString(),
    userId: (json['user_id'] ?? '').toString(),
    startTime:
        DateTime.tryParse((json['start_time'] ?? '').toString()) ??
        DateTime.now(),
    endTime: DateTime.tryParse((json['end_time'] ?? '').toString()),
    preStress: (json['pre_stress'] as num?)?.toDouble() ?? 0,
    postStress: (json['post_stress'] as num?)?.toDouble(),
    pssPreScore: (json['pss_pre_score'] as num?)?.toInt(),
    pssPostScore: (json['pss_post_score'] as num?)?.toInt(),
    moodTag: json['mood_tag']?.toString(),
  );
}

/// A session with aggregate stats. Mirrors `SessionDetailOut`.
class SessionDetail extends SessionData {
  const SessionDetail({
    required super.sessionId,
    required super.userId,
    required super.startTime,
    super.endTime,
    super.preStress,
    super.postStress,
    super.pssPreScore,
    super.pssPostScore,
    super.moodTag,
    this.readingCount = 0,
    this.avgStress,
    this.stressDelta,
  });

  final int readingCount;
  final double? avgStress;
  final double? stressDelta; // pre_stress - post_stress (>0 = improved)

  factory SessionDetail.fromJson(Map<String, dynamic> json) => SessionDetail(
    sessionId: (json['session_id'] ?? '').toString(),
    userId: (json['user_id'] ?? '').toString(),
    startTime:
        DateTime.tryParse((json['start_time'] ?? '').toString()) ??
        DateTime.now(),
    endTime: DateTime.tryParse((json['end_time'] ?? '').toString()),
    preStress: (json['pre_stress'] as num?)?.toDouble() ?? 0,
    postStress: (json['post_stress'] as num?)?.toDouble(),
    pssPreScore: (json['pss_pre_score'] as num?)?.toInt(),
    pssPostScore: (json['pss_post_score'] as num?)?.toInt(),
    moodTag: json['mood_tag']?.toString(),
    readingCount: (json['reading_count'] as num?)?.toInt() ?? 0,
    avgStress: (json['avg_stress'] as num?)?.toDouble(),
    stressDelta: (json['stress_delta'] as num?)?.toDouble(),
  );
}

/// Session lifecycle against the backend (start / list / detail / end).
class SessionRepository {
  SessionRepository._();
  static final SessionRepository instance = SessionRepository._();

  Future<SessionData> start({int? pssPreScore, String? moodTag}) async {
    final data = await ApiClient.instance.postJson(
      '/sessions',
      data: {
        'pss_pre_score': ?pssPreScore,
        'mood_tag': ?moodTag,
      },
    );
    ApiClient.instance
      ..invalidate('/sessions')
      ..invalidate('/dashboard');
    return SessionData.fromJson(data);
  }

  Future<List<SessionData>> list({int limit = 20, int offset = 0}) async {
    final rows = await ApiClient.instance.getListCached(
      '/sessions',
      query: {'limit': limit, 'offset': offset},
    );
    return rows
        .whereType<Map>()
        .map((e) => SessionData.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<SessionDetail> detail(String sessionId) async {
    final data = await ApiClient.instance.getJson('/sessions/$sessionId');
    return SessionDetail.fromJson(data);
  }

  Future<SessionDetail> end(String sessionId, {int? pssPostScore}) async {
    final data = await ApiClient.instance.patchJson(
      '/sessions/$sessionId/end',
      data: {'pss_post_score': ?pssPostScore},
    );
    ApiClient.instance
      ..invalidate('/sessions')
      ..invalidate('/dashboard');
    return SessionDetail.fromJson(data);
  }
}
