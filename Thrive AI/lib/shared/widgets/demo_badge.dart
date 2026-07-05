import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A small, muted pill that marks a surface whose numbers are NOT live user
/// data — either demo/sample content or a derived estimate with no backend
/// source yet. Honesty by design: it must be impossible to mistake such a
/// surface for a real reading (Phase 3).
class DemoBadge extends StatelessWidget {
  const DemoBadge({super.key, this.label = 'Demo'});

  /// Use 'Demo' for sample content, 'Estimated' for derived-but-not-measured.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.textLight.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: AppColors.textLight.withValues(alpha: 0.30)),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: AppColors.textSub,
          fontWeight: FontWeight.w600,
          fontSize: 10,
        ),
      ),
    );
  }
}
