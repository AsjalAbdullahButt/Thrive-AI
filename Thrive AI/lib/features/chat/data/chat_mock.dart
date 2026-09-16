import '../models/chat_message.dart';

/// Seed conversation, quick replies and canned assistant responses.
abstract final class ChatMock {
  static const List<ChatMessage> initial = [
    ChatMessage(
      sender: ChatSender.bot,
      text:
          "Hi 👋 I'm your Thrive Assistant. How are you feeling right now? "
          "I'm here to talk things through whenever you need.",
    ),
  ];

  static const List<String> quickReplies = [
    'Breathing exercise',
    'View my data',
    'Talk more',
  ];

  static const String sampleVoiceInput =
      "I've been feeling a bit stressed lately.";
}
