import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/mood_point.dart';

/// A simple bar chart of mood over time, built from plain containers.
class MoodBarChart extends StatelessWidget {
  const MoodBarChart({super.key, required this.points, this.height = 150});

  final List<MoodPoint> points;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final point in points)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: point.value.clamp(0.05, 1.0),
                        widthFactor: 0.42,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: AppGradients.primary,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(point.emoji, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(
                    point.label,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
