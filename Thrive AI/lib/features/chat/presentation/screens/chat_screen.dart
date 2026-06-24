import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../data/chat_mock.dart';
import '../../models/chat_message.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_options_sheet.dart';
import '../widgets/mood_context_pill.dart';
import '../widgets/quick_reply_chip.dart';
import '../widgets/typing_indicator.dart';

/// AI assistant tab — bot/user bubbles, quick replies, typing indicator and a
/// mock voice-input mic.
class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.moodEmoji,
    required this.moodLabel,
  });

  final String moodEmoji;
  final String moodLabel;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> _messages = [...ChatMock.initial];
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  bool _typing = false;
  bool _listening = false;
  Timer? _botTimer;
  Timer? _micTimer;

  @override
  void dispose() {
    _botTimer?.cancel();
    _micTimer?.cancel();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      _messages.add(ChatMessage(sender: ChatSender.user, text: trimmed));
      _controller.clear();
      _typing = true;
    });
    _scrollToBottom();
    _botTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() {
        _typing = false;
        _messages.add(
          ChatMessage(sender: ChatSender.bot, text: ChatMock.reply(trimmed)),
        );
      });
      _scrollToBottom();
    });
  }

  void _toggleMic() {
    if (_listening) {
      setState(() => _listening = false);
      _micTimer?.cancel();
      return;
    }
    setState(() => _listening = true);
    _micTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _controller.text = ChatMock.sampleVoiceInput;
        _controller.selection = TextSelection.collapsed(
          offset: _controller.text.length,
        );
      });
    });
  }

  void _quickReply(String label) {
    switch (label) {
      case 'Breathing exercise':
        Navigator.pushNamed(context, AppRoutes.breathingSession);
      case 'View my data':
        Navigator.pushNamed(context, AppRoutes.analytics);
      default:
        _send('I’d like to talk a bit more about how I’m feeling.');
    }
  }

  Future<void> _openOptions() async {
    final option = await ChatOptionsSheet.show(context);
    if (!mounted || option == null) return;
    switch (option) {
      case ChatOption.clear:
        setState(() {
          _messages
            ..clear()
            ..addAll(ChatMock.initial);
          _typing = false;
        });
        _snack('Conversation cleared');
      case ChatOption.mute:
        _snack('Notifications muted');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        gradient: AppGradients.logoMark,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: const Text('🤖', style: TextStyle(fontSize: 22)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Thrive Assistant',
                            style: AppTypography.title.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Active now',
                                style: AppTypography.caption.copyWith(
                                  color: AppColors.lavender,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    GradientHeader.iconButton(
                      icon: LucideIcons.moreVertical,
                      onTap: _openOptions,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                MoodContextPill(
                  emoji: widget.moodEmoji,
                  label: widget.moodLabel,
                ),
              ],
            ),
          ),
          Expanded(
            child: ResponsiveContent(
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                children: [
                  for (final message in _messages) ChatBubble(message: message),
                  if (_typing) const TypingIndicator(),
                ],
              ),
            ),
          ),
          ResponsiveContent(
            child: SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final reply in ChatMock.quickReplies)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Center(
                        child: QuickReplyChip(
                          label: reply,
                          onTap: () => _quickReply(reply),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          ChatInputBar(
            controller: _controller,
            onSend: () => _send(_controller.text),
            onMic: _toggleMic,
            isListening: _listening,
          ),
        ],
      ),
    );
  }
}
