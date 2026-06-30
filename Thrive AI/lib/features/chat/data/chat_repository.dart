import '../../../core/network/api_client.dart';

/// One model-grounded reply from POST /chat.
class ChatTurn {
  const ChatTurn({
    required this.reply,
    required this.stressState,
    required this.confidence,
    required this.flagged,
    required this.sessionId,
  });

  final String reply;
  final String stressState;
  final double confidence;
  final bool flagged;
  final String sessionId;

  factory ChatTurn.fromJson(Map<String, dynamic> json) => ChatTurn(
    reply: (json['reply'] ?? '').toString(),
    stressState: (json['stress_state'] ?? 'unknown').toString(),
    confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    flagged: json['flagged'] == true,
    sessionId: (json['session_id'] ?? '').toString(),
  );
}

/// Talks to the backend chat endpoint and keeps the conversation pinned to one
/// server session (the backend resolves/creates it; we echo the id back).
class ChatRepository {
  ChatRepository._();
  static final ChatRepository instance = ChatRepository._();

  String? _sessionId;

  Future<ChatTurn> send(String message) async {
    final data = await ApiClient.instance.postJson(
      '/chat',
      data: {'message': message, 'session_id': _sessionId},
    );
    final turn = ChatTurn.fromJson(data);
    if (turn.sessionId.isNotEmpty) _sessionId = turn.sessionId;
    return turn;
  }

  /// Forget the current conversation session (e.g. on sign-out).
  void reset() => _sessionId = null;
}
