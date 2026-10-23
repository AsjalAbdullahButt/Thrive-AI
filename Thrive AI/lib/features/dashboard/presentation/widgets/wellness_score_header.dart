import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/gradient_header.dart';

/// The dashboard's navy hero header: greeting, notification bell, wellness
/// score ring and current mood tag.
class WellnessScoreHeader extends StatelessWidget {
  const WellnessScoreHeader({
    super.key,
    required this.name,
    required this.score,
    required this.moodEmoji,
    required this.moodLabel,
    required this.onBellTap,
    this.isDemo = false,
  });

  final String name;
  final int score;
  final String moodEmoji;
  final String moodLabel;
  final VoidCallback onBellTap;

  /// True when [score] is sample content (no live readings yet).
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    return GradientHeader(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Good morning,',
                      style: AppTypography.body.copyWith(
                        color: AppColors.lavender,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      style: AppTypography.h2.copyWith(color: AppColors.white),
                    ),
                  ],
                ),
              ),
              GradientHeader.iconButton(
                icon: LucideIcons.bell,
                onTap: onBellTap,
                showDot: true,
                label: 'Notifications',
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              SizedBox(
                width: 88,
                height: 88,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 88,
                      height: 88,
                      child: CircularProgressIndicator(
                        value: score / 100,
                        strokeWidth: 7,
                        backgroundColor: AppColors.white.withValues(
                          alpha: 0.18,
                        ),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.mint,
                        ),
                      ),
                    ),
                    Text(
                      '$score',
                      style: AppTypography.displayScore.copyWith(
                        fontSize: 30,
                        color: AppColors.white,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'WELLNESS SCORE',
                            style: AppTypography.label.copyWith(
                              color: AppColors.mint,
                            ),
                          ),
                        ),
                        if (isDemo) ...[
                          const SizedBox(width: 8),
                          const DemoBadge(onDark: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "You're doing great today",
                      style: AppTypography.body.copyWith(
                        color: AppColors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(50),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(moodEmoji, style: const TextStyle(fontSize: 15)),
                          const SizedBox(width: 6),
                          Text(
                            moodLabel,
                            style: AppTypography.cardTitle.copyWith(
                              color: AppColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
