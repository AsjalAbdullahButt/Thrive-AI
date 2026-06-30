import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/chat_message.dart';

/// A single conversation bubble — gradient for the user, white card for the bot
/// (prefixed with the assistant avatar). Failed user messages show a subtle
/// on-theme "Couldn't send · Retry" affordance.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message, this.onRetry});

  final ChatMessage message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final failed = message.hasFailed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[const _BotAvatar(), const SizedBox(width: 8)],
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: context.w(0.74)),
                  child: Semantics(
                    label:
                        '${isUser ? 'You said' : 'Thrive said'}: ${message.text}',
                    excludeSemantics: true,
                    child: Opacity(
                    opacity: failed ? 0.55 : 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        gradient: isUser ? AppGradients.primary : null,
                        color: isUser ? null : AppColors.white,
                        border: isUser
                            ? null
                            : Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(18),
                          topRight: const Radius.circular(18),
                          bottomLeft: Radius.circular(isUser ? 18 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 18),
                        ),
                      ),
                      child: Text(
                        message.text,
                        style: AppTypography.body.copyWith(
                          color: isUser ? AppColors.white : AppColors.textMain,
                          height: 1.4,
                        ),
                      ),
                    ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (failed)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 2),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onRetry,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.rotateCw,
                      size: 12,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      "Couldn't send · Retry",
                      style: AppTypography.caption.copyWith(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BotAvatar extends StatelessWidget {
  const _BotAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: const BoxDecoration(
        gradient: AppGradients.logoMark,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: const Text('🤖', style: TextStyle(fontSize: 15)),
    );
  }
}
