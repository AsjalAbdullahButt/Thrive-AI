import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';

/// Shared profile hero — avatar, name and patient id, with optional back and
/// edit affordances. Reused by the profile hub and personal details.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.emoji,
    required this.name,
    required this.subtitle,
    this.onBack,
    this.onEdit,
  });

  final String emoji;
  final String name;
  final String subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final hasTopRow = onBack != null || onEdit != null;
    return GradientHeader(
      child: Column(
        children: [
          if (hasTopRow)
            Row(
              children: [
                if (onBack != null)
                  GradientHeader.iconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: onBack!,
                    label: 'Back',
                  ),
                const Spacer(),
                if (onEdit != null)
                  GradientHeader.iconButton(
                    icon: LucideIcons.edit3,
                    onTap: onEdit!,
                    label: 'Edit profile',
                  ),
              ],
            ),
          SizedBox(height: hasTopRow ? 16 : 4),
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              gradient: AppGradients.logoMark,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(emoji, style: const TextStyle(fontSize: 40)),
          ),
          const SizedBox(height: 14),
          Text(name, style: AppTypography.h2.copyWith(color: AppColors.white)),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(50),
            ),
            child: Text(
              'Patient ID $subtitle',
              style: AppTypography.caption.copyWith(color: AppColors.mint),
            ),
          ),
        ],
      ),
    );
  }
}
