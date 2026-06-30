import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_typography.dart';

/// The shared text input used across auth and profile forms.
///
/// Passing [errorText] turns the border red and shows an inline, on-theme error
/// line beneath the field. When [errorText] is null the field looks exactly as
/// before (the validation support is purely additive).
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefixIcon,
    this.suffix,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.textInputAction,
    this.enabled = true,
    this.errorText,
    this.inputFormatters,
    this.autofillHints,
    this.onSubmitted,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final bool enabled;

  /// Inline error message; null = valid (no error shown).
  final String? errorText;
  final List<TextInputFormatter>? inputFormatters;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;

  bool get _hasError => errorText != null;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label!.toUpperCase(), style: AppTypography.label),
          const SizedBox(height: 8),
        ],
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          onChanged: onChanged,
          textInputAction: textInputAction,
          enabled: enabled,
          inputFormatters: inputFormatters,
          autofillHints: autofillHints,
          onSubmitted: onSubmitted,
          style: AppTypography.body.copyWith(
            color: AppColors.textMain,
            fontSize: 14,
          ),
          cursorColor: AppColors.teal,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: AppTypography.body.copyWith(color: AppColors.textLight),
            filled: true,
            fillColor: AppColors.white,
            prefixIcon: prefixIcon == null
                ? null
                : Icon(
                    prefixIcon,
                    color: _hasError ? AppColors.danger : AppColors.textLight,
                    size: 20,
                  ),
            suffixIcon: suffix,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: _border(AppColors.border),
            enabledBorder: _border(
              _hasError ? AppColors.danger : AppColors.border,
            ),
            focusedBorder: _border(
              _hasError ? AppColors.danger : AppColors.teal,
              width: 1.6,
            ),
            disabledBorder: _border(AppColors.border),
          ),
        ),
        if (_hasError) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: AppTypography.caption.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1.2}) {
    return OutlineInputBorder(
      borderRadius: AppRadii.smallRadius,
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
