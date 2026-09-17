import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';

/// The bottom chat composer: mic toggle, text field and gradient send button.
class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onMic,
    required this.isListening,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onMic;
  final bool isListening;

  /// The backend caps a chat message at 4000 chars; mirror it client-side.
  static const int maxChars = 4000;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final len = controller.text.characters.length;
            final over = len > maxChars;
            final canSend = controller.text.trim().isNotEmpty && !over;
            void guardedSend() {
              if (!canSend) return;
              HapticFeedback.lightImpact();
              onSend();
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Semantics(
                      button: true,
                      label: isListening
                          ? 'Stop voice input'
                          : 'Start voice input',
                      child: _MicButton(
                        isListening: isListening,
                        onTap: onMic,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        style: AppTypography.body.copyWith(
                          color: AppColors.textMain,
                        ),
                        cursorColor: AppColors.teal,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => guardedSend(),
                        decoration: InputDecoration(
                          isDense: true,
                          hintText: isListening
                              ? 'Listening…'
                              : 'Type a message…',
                          hintStyle: AppTypography.body.copyWith(
                            color: AppColors.textLight,
                          ),
                          filled: true,
                          fillColor: AppColors.bodyBg,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: const OutlineInputBorder(
                            borderRadius: AppRadii.pillRadius,
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      enabled: canSend,
                      label: 'Send message',
                      child: Opacity(
                        opacity: canSend ? 1 : 0.5,
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: canSend ? guardedSend : null,
                            child: Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                gradient: AppGradients.primary,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const Icon(
                                LucideIcons.send,
                                color: AppColors.white,
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (len > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$len/$maxChars',
                        style: AppTypography.caption.copyWith(
                          color: over ? AppColors.danger : AppColors.textLight,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MicButton extends StatefulWidget {
  const _MicButton({required this.isListening, required this.onTap});

  final bool isListening;
  final VoidCallback onTap;

  @override
  State<_MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<_MicButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isListening) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_MicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isListening) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listening = widget.isListening;
    return GestureDetector(
      onTap: widget.onTap,
      child: ScaleTransition(
        scale: Tween(begin: 1.0, end: 1.15).animate(_controller),
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: listening
                ? AppColors.danger.withValues(alpha: 0.15)
                : AppColors.bodyBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: listening ? AppColors.danger : AppColors.border,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            LucideIcons.mic,
            size: 20,
            color: listening ? AppColors.danger : AppColors.textSub,
          ),
        ),
      ),
    );
  }
}
