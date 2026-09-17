import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// A horizontal gauge showing where a value sits relative to its healthy band.
class VitalRangeBar extends StatelessWidget {
  const VitalRangeBar({
    super.key,
    required this.value,
    required this.low,
    required this.high,
    this.markerColor = AppColors.navy,
  });

  final double value;
  final double low;
  final double high;
  final Color markerColor;

  @override
  Widget build(BuildContext context) {
    final span = high - low;
    final min = (low - span * 0.6).clamp(0, double.infinity).toDouble();
    final max = high + span * 0.6;
    final total = max - min;

    double frac(double v) => ((v - min) / total).clamp(0.0, 1.0);
    final inRange = value >= low && value <= high;
    final valueLabel = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label:
              'Value $valueLabel, ${inRange ? 'within' : 'outside'} the '
              'healthy range of ${low.toStringAsFixed(0)} to '
              '${high.toStringAsFixed(0)}',
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final lowX = frac(low) * width;
                final highX = frac(high) * width;
                final markerX = (frac(value) * width).clamp(
                  6.0,
                  width - 6.0,
                );

                return SizedBox(
                  height: 28,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: 11,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 11,
                        left: lowX,
                        width: highX - lowX,
                        child: Container(
                          height: 8,
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        left: markerX - 9,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: markerColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.white,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Low ${low.toStringAsFixed(0)}', style: AppTypography.caption),
            Text('Healthy range', style: AppTypography.caption),
            Text(
              'High ${high.toStringAsFixed(0)}',
              style: AppTypography.caption,
            ),
          ],
        ),
      ],
    );
  }
}
