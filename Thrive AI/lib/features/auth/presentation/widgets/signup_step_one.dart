import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_text_field.dart';

/// Step 1 of sign-up — basic identity details.
class SignupStepOne extends StatelessWidget {
  const SignupStepOne({
    super.key,
    required this.nameController,
    required this.emailController,
    this.nameError,
    this.emailError,
    this.onChanged,
  });

  final TextEditingController nameController;
  final TextEditingController emailController;
  final String? nameError;
  final String? emailError;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tell us about you', style: AppTypography.title),
        const SizedBox(height: 6),
        Text('Start with your basic details.', style: AppTypography.body),
        const SizedBox(height: 24),
        AppTextField(
          controller: nameController,
          label: 'Full Name',
          hint: 'Sarah Chen',
          prefixIcon: LucideIcons.user,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          errorText: nameError,
          onChanged: (_) => onChanged?.call(),
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: emailController,
          label: 'Email',
          hint: 'you@email.com',
          prefixIcon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          errorText: emailError,
          onChanged: (_) => onChanged?.call(),
        ),
      ],
    );
  }
}
