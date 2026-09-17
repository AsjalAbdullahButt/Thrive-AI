import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_text_field.dart';

/// Step 3 of sign-up — profile details, gender and terms acceptance.
class SignupStepThree extends StatelessWidget {
  const SignupStepThree({
    super.key,
    required this.ageController,
    required this.selectedGender,
    required this.onGenderChanged,
    required this.termsAccepted,
    required this.onTermsChanged,
    this.ageError,
  });

  final TextEditingController ageController;
  final String? selectedGender;
  final ValueChanged<String> onGenderChanged;
  final bool termsAccepted;
  final ValueChanged<bool> onTermsChanged;
  final String? ageError;

  static const _genders = ['Female', 'Male', 'Non-binary', 'Prefer not to say'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Almost there', style: AppTypography.title),
        const SizedBox(height: 6),
        Text(
          'A few profile details to personalize Thrive.',
          style: AppTypography.body,
        ),
        const SizedBox(height: 24),
        AppTextField(
          controller: ageController,
          label: 'Age',
          hint: '24',
          prefixIcon: LucideIcons.calendar,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          errorText: ageError,
        ),
        const SizedBox(height: 20),
        Text('GENDER', style: AppTypography.label),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final g in _genders)
              _SelectChip(
                label: g,
                selected: selectedGender == g,
                onTap: () => onGenderChanged(g),
              ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: 'Accept Terms of Service and Privacy Policy',
              checked: termsAccepted,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTermsChanged(!termsAccepted),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: termsAccepted ? AppColors.teal : AppColors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: termsAccepted
                          ? AppColors.teal
                          : AppColors.border,
                      width: 1.5,
                    ),
                  ),
                  child: termsAccepted
                      ? const Icon(
                          LucideIcons.check,
                          size: 15,
                          color: AppColors.white,
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: AppTypography.bodySmall,
                  children: [
                    TextSpan(
                      text: 'I agree to the Terms of Service and ',
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => onTermsChanged(!termsAccepted),
                    ),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.teal,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.teal,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => Navigator.pushNamed(
                              context,
                              AppRoutes.privacyPolicy,
                            ),
                    ),
                    TextSpan(
                      text: '.',
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => onTermsChanged(!termsAccepted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SelectChip extends StatelessWidget {
  const _SelectChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal : AppColors.white,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(
            color: selected ? AppColors.teal : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: selected ? AppColors.white : AppColors.textSub,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
