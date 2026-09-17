import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';

/// A tappable suggested reply shown above the chat input.
class QuickReplyChip extends StatelessWidget {
  const QuickReplyChip({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.tealLight,
      borderRadius: AppRadii.pillRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: AppRadii.pillRadius,
            border: Border.all(color: AppColors.teal.withValues(alpha: 0.4)),
          ),
          child: Text(
            label,
            style: AppTypography.cardTitle.copyWith(color: AppColors.tealDark),
          ),
        ),
      ),
    );
  }
}
