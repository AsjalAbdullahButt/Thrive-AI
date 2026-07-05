import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_typography.dart';

/// A themed yes/no confirmation dialog. Returns true only if the user confirms.
/// Used to guard destructive actions (logout, disconnect device) — flaw #14.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(borderRadius: AppRadii.smallRadius),
      title: Text(title, style: AppTypography.title),
      content: Text(message, style: AppTypography.body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(
            cancelLabel,
            style: AppTypography.cardTitle.copyWith(color: AppColors.textSub),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            confirmLabel,
            style: AppTypography.cardTitle.copyWith(
              color: destructive ? AppColors.danger : AppColors.teal,
            ),
          ),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
