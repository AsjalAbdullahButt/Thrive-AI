import '../models/chat_message.dart';

/// Seed conversation, quick replies and canned assistant responses.
abstract final class ChatMock {
  static const List<ChatMessage> initial = [
    ChatMessage(
      sender: ChatSender.bot,
      text:
          "Hi Sarah 👋 I'm your Thrive Assistant. I noticed your stress was a "
          "little elevated today — how are you feeling right now?",
    ),
  ];

  static const List<String> quickReplies = [
    'Breathing exercise',
    'View my data',
    'Talk more',
  ];

  static const String sampleVoiceInput =
      "I've been feeling a bit stressed lately.";

  /// Returns a canned, keyword-aware assistant reply.
  static String reply(String message) {
    final text = message.toLowerCase();
    if (text.contains('stress') ||
        text.contains('anxious') ||
        text.contains('anxiety') ||
        text.contains('overwhelm')) {
      return "I'm sorry you're feeling stressed. A short breathing exercise can "
          "calm your nervous system quickly. Would you like to start one?";
    }
    if (text.contains('sleep') || text.contains('tired')) {
      return 'Sleep has a big impact on mood. A consistent bedtime and a '
          'wind-down routine really help. I can guide you through one.';
    }
    if (text.contains('sad') ||
        text.contains('low') ||
        text.contains('down')) {
      return 'Thank you for sharing that — low moods are completely valid. A '
          'few slow breaths and a short walk can help shift how you feel.';
    }
    if (text.contains('thank')) {
      return "You're very welcome. I'm always here whenever you need me. 💙";
    }
    return "I hear you. Tell me a little more about what's on your mind, and "
        "we'll work through it together.";
  }
}
