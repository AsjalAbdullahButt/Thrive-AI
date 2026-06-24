import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';

/// The animated breathing guide. Pure render: the parent drives [scale] from an
/// [AnimationController] and supplies the current [label].
class BreathingCircle extends StatelessWidget {
  const BreathingCircle({
    super.key,
    required this.scale,
    required this.label,
  });

  final double scale;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      height: 280,
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            _ring(280 * scale, 0.08),
            _ring(220 * scale, 0.14),
            Transform.scale(
              scale: scale,
              child: Container(
                width: 160,
                height: 160,
                decoration: const BoxDecoration(
                  gradient: AppGradients.logoMark,
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Text(
              label,
              style: AppTypography.title.copyWith(color: AppColors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ring(double size, double opacity) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.mint.withValues(alpha: opacity),
      ),
    );
  }
}
