import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_typography.dart';

/// A themed inline error with a Retry action, used by data screens when a live
/// fetch fails. Styling uses the existing design tokens so it reads as part of
/// the app, not a system error.
class ErrorRetry extends StatelessWidget {
  const ErrorRetry({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = 'Couldn’t load this',
  });

  final String message;
  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.tealLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.cloudOff,
              color: AppColors.tealDark,
              size: 28,
            ),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: AppTypography.title),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTypography.body,
          ),
          const SizedBox(height: 20),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: AppRadii.pillRadius,
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: AppRadii.pillRadius,
                  border: Border.all(color: AppColors.teal, width: 1.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.refreshCw,
                      color: AppColors.teal,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Retry',
                      style: AppTypography.cardTitle.copyWith(
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
