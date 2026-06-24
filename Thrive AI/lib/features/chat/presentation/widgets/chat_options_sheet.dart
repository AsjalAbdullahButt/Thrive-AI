import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// Actions available from the chat overflow menu.
enum ChatOption { clear, mute }

/// Bottom sheet of chat options. Returns the chosen [ChatOption] via [show].
class ChatOptionsSheet extends StatelessWidget {
  const ChatOptionsSheet({super.key});

  static Future<ChatOption?> show(BuildContext context) {
    return showModalBottomSheet<ChatOption>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const ChatOptionsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 8),
            _OptionRow(
              icon: LucideIcons.trash2,
              label: 'Clear conversation',
              color: AppColors.danger,
              onTap: () => Navigator.pop(context, ChatOption.clear),
            ),
            _OptionRow(
              icon: LucideIcons.bellOff,
              label: 'Mute notifications',
              color: AppColors.textMain,
              onTap: () => Navigator.pop(context, ChatOption.mute),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(width: 16),
            Text(
              label,
              style: AppTypography.cardTitle.copyWith(
                color: color,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
