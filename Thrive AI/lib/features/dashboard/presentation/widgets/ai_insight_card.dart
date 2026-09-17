import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../models/ai_insight.dart';

/// Dashboard card surfacing the latest AI insight with a call to view its
/// recommendation.
class AiInsightCard extends StatelessWidget {
  const AiInsightCard({super.key, required this.insight, required this.onView});

  final AiInsight insight;
  final VoidCallback onView;

  Color get _accent => switch (insight.level) {
    InsightLevel.calm => AppColors.success,
    InsightLevel.watch => AppColors.warning,
    InsightLevel.alert => AppColors.danger,
  };

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onView,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: 'rec-emoji-${insight.recommendationId}',
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _accent.withValues(alpha: 0.15),
                    borderRadius: AppRadii.smallRadius,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    insight.emoji,
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI INSIGHT',
                      style: AppTypography.label.copyWith(color: _accent),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      insight.title,
                      style: AppTypography.cardTitle.copyWith(fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(insight.message, style: AppTypography.body),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  'View Recommendation',
                  style: AppTypography.cardTitle.copyWith(
                    color: AppColors.teal,
                  ),
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                LucideIcons.arrowRight,
                color: AppColors.teal,
                size: 18,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
