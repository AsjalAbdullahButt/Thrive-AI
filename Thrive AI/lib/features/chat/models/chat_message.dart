/// Who authored a chat message.
enum ChatSender { user, bot }

/// Delivery status (only meaningful for user messages).
enum ChatStatus { sent, failed }

/// A single message in the assistant conversation.
class ChatMessage {
  const ChatMessage({
    required this.sender,
    required this.text,
    this.status = ChatStatus.sent,
    this.id,
  });

  final ChatSender sender;
  final String text;
  final ChatStatus status;

  /// Stable id for user messages so a failed send can be located and retried.
  final String? id;

  bool get isUser => sender == ChatSender.user;
  bool get hasFailed => status == ChatStatus.failed;

  ChatMessage copyWith({ChatStatus? status}) => ChatMessage(
    sender: sender,
    text: text,
    status: status ?? this.status,
    id: id,
  );
}
