import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';

/// A segmented pill that switches a chart's time window. Reused by analytics,
/// vital detail and the dashboard mood chart.
class PeriodSelector extends StatelessWidget {
  const PeriodSelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.periods = ChartPeriod.values,
  });

  final ChartPeriod selected;
  final ValueChanged<ChartPeriod> onChanged;
  final List<ChartPeriod> periods;

  static String labelFor(ChartPeriod period) => switch (period) {
    ChartPeriod.week => '7D',
    ChartPeriod.month => '1M',
    ChartPeriod.quarter => '3M',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.bodyBg,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final period in periods)
            GestureDetector(
              onTap: () => onChanged(period),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: selected == period
                      ? AppColors.teal
                      : Colors.transparent,
                  borderRadius: AppRadii.pillRadius,
                ),
                child: Text(
                  labelFor(period),
                  style: AppTypography.cardTitle.copyWith(
                    color: selected == period
                        ? AppColors.white
                        : AppColors.textSub,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
