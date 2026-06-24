/// Who authored a chat message.
enum ChatSender { user, bot }

/// A single message in the assistant conversation.
class ChatMessage {
  const ChatMessage({required this.sender, required this.text});

  final ChatSender sender;
  final String text;

  bool get isUser => sender == ChatSender.user;
}
