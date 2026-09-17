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

  /// A words-only summary of the plotted mood trend, for screen readers —
  /// each bar's height (the actual value) has no textual equivalent
  /// otherwise, only the day label beneath it.
  String get _semanticLabel {
    if (points.isEmpty) return 'Mood trend chart, no data yet';
    final avg =
        points.map((p) => p.value).reduce((a, b) => a + b) / points.length;
    final mood = switch (avg) {
      >= 0.66 => 'mostly calm',
      >= 0.34 => 'mixed',
      _ => 'mostly low',
    };
    return 'Mood trend chart, $mood this period, averaging '
        '${(avg * 100).round()} out of 100';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semanticLabel,
      child: SizedBox(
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
      ),
    );
  }
}
