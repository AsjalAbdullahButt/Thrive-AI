import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../data/chat_mock.dart';
import '../../data/chat_repository.dart';
import '../../data/speech_service.dart';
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

  @override
  void dispose() {
    SpeechService.instance.cancel();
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

  Future<void> _send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _typing) return;
    final message = ChatMessage(
      sender: ChatSender.user,
      text: trimmed,
      id: DateTime.now().microsecondsSinceEpoch.toString(),
    );
    setState(() {
      _messages.add(message);
      _controller.clear();
      _typing = true;
    });
    _scrollToBottom();
    await _deliver(message);
  }

  /// Send [userMessage] to the model-grounded backend; append the reply, or mark
  /// the message failed (with inline retry) without losing the user's text.
  Future<void> _deliver(ChatMessage userMessage) async {
    try {
      final turn = await ChatRepository.instance.send(userMessage.text);
      if (!mounted) return;
      setState(() {
        _typing = false;
        _messages.add(ChatMessage(sender: ChatSender.bot, text: turn.reply));
      });
      _scrollToBottom();
    } on ApiException catch (e) {
      _markFailed(userMessage, e.message);
    } catch (_) {
      _markFailed(userMessage, 'Something went wrong. Tap the message to retry.');
    }
  }

  void _markFailed(ChatMessage message, String reason) {
    if (!mounted) return;
    setState(() {
      _typing = false;
      _setStatus(message.id, ChatStatus.failed);
    });
    _snack(reason);
  }

  void _setStatus(String? id, ChatStatus status) {
    if (id == null) return;
    final i = _messages.indexWhere((m) => m.id == id);
    if (i != -1) _messages[i] = _messages[i].copyWith(status: status);
  }

  Future<void> _retry(ChatMessage message) async {
    if (_typing) return;
    setState(() {
      _setStatus(message.id, ChatStatus.sent);
      _typing = true;
    });
    _scrollToBottom();
    await _deliver(message);
  }

  /// Toggle live voice input. Transcribes into the input field; the finalized
  /// transcript is sent through the same /chat pipeline as a typed message.
  Future<void> _toggleMic() async {
    if (_listening) {
      await SpeechService.instance.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }

    final ready = await SpeechService.instance.prepare();
    if (!mounted) return;
    switch (ready) {
      case SpeechReadyState.permanentlyDenied:
        unawaited(_micPermissionSheet());
        return;
      case SpeechReadyState.denied:
        _snack('Microphone access is needed for voice input.');
        return;
      case SpeechReadyState.unavailable:
        _snack("Voice input isn't available on this device.");
        return;
      case SpeechReadyState.ready:
        break;
    }

    setState(() => _listening = true);
    await SpeechService.instance.start(
      onResult: (text, isFinal) {
        if (!mounted) return;
        setState(() {
          _controller.text = text;
          _controller.selection = TextSelection.collapsed(
            offset: _controller.text.length,
          );
        });
        if (isFinal) {
          if (mounted) setState(() => _listening = false);
          final finalText = text.trim();
          if (finalText.isNotEmpty) _send(finalText);
        }
      },
      onDone: () {
        if (mounted && _listening) setState(() => _listening = false);
      },
      onError: (message) {
        if (!mounted) return;
        setState(() => _listening = false);
        _snack(message);
      },
    );
  }

  Future<void> _micPermissionSheet() async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.navy,
          content: Text(
            'Microphone access is off. Enable it in Settings to use voice.',
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
          action: SnackBarAction(
            label: 'Settings',
            textColor: AppColors.mint,
            onPressed: SpeechService.instance.openSettings,
          ),
        ),
      );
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
                          ListenableBuilder(
                            listenable: ConnectivityService.instance,
                            builder: (context, _) {
                              final online =
                                  !ConnectivityService.instance.isOffline;
                              return Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: online
                                          ? AppColors.success
                                          : AppColors.textLight,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    online ? 'Active now' : 'Offline',
                                    style: AppTypography.caption.copyWith(
                                      color: AppColors.lavender,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    GradientHeader.iconButton(
                      icon: LucideIcons.moreVertical,
                      onTap: _openOptions,
                      label: 'Chat options',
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
                  for (final message in _messages)
                    ChatBubble(
                      message: message,
                      onRetry: message.hasFailed
                          ? () => _retry(message)
                          : null,
                    ),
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
