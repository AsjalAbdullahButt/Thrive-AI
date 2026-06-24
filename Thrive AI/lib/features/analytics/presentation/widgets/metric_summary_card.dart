import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../models/trend_point.dart';
import 'trend_chart.dart';

/// Summarizes a single metric: label, current value, change and a sparkline.
class MetricSummaryCard extends StatelessWidget {
  const MetricSummaryCard({
    super.key,
    required this.emoji,
    required this.label,
    required this.value,
    required this.delta,
    required this.positive,
    required this.points,
    required this.color,
  });

  final String emoji;
  final String label;
  final String value;
  final String delta;
  final bool positive;
  final List<TrendPoint> points;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final deltaColor = positive ? AppColors.success : AppColors.danger;
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(emoji, style: const TextStyle(fontSize: 16)),
                    const SizedBox(width: 8),
                    Text(label, style: AppTypography.cardTitle),
                  ],
                ),
                const SizedBox(height: 10),
                Text(value, style: AppTypography.h2.copyWith(fontSize: 22)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      positive
                          ? LucideIcons.trendingUp
                          : LucideIcons.trendingDown,
                      size: 14,
                      color: deltaColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      delta,
                      style: AppTypography.caption.copyWith(
                        color: deltaColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 88,
            child: TrendChart(
              points: points,
              color: color,
              height: 52,
              showLabels: false,
            ),
          ),
        ],
      ),
    );
  }
}
