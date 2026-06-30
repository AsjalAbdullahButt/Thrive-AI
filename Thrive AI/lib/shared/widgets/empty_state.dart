import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// A themed empty state shown when a live fetch succeeds but there's no data
/// yet (e.g. the backend's `has_data:false`). Styled with the design tokens.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = LucideIcons.sparkles,
    this.action,
  });

  final String title;
  final String message;
  final IconData icon;

  /// Optional call-to-action (e.g. "Start a session").
  final Widget? action;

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
            child: Icon(icon, color: AppColors.tealDark, size: 28),
          ),
          const SizedBox(height: 18),
          Text(title, textAlign: TextAlign.center, style: AppTypography.title),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center, style: AppTypography.body),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}
