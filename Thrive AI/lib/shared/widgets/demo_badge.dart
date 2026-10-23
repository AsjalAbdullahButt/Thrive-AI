import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A small, muted pill that marks a surface whose numbers are NOT live user
/// data — either demo/sample content or a derived estimate with no backend
/// source yet. Honesty by design: it must be impossible to mistake such a
/// surface for a real reading (Phase 3).
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.label = 'Demo', this.onDark = false});

  /// Use 'Demo' for sample content, 'Estimated' for derived-but-not-measured.
  final String label;

  /// Light-on-dark styling for use over the navy gradient headers.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final tint = onDark ? AppColors.white : AppColors.textLight;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: onDark ? 0.16 : 0.14),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: tint.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: onDark ? AppColors.white : AppColors.textSub,
          fontWeight: FontWeight.w600,
          fontSize: 10,
        ),
      ),
    );
  }
}
