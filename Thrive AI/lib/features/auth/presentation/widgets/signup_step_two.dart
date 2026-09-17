import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_text_field.dart';
import 'password_strength_bar.dart';

/// Step 2 of sign-up — password with a live strength meter and confirmation.
class SignupStepTwo extends StatefulWidget {
  const SignupStepTwo({
    super.key,
    required this.passwordController,
    required this.confirmController,
    this.passwordError,
    this.confirmError,
    this.onChanged,
  });

  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final String? passwordError;
  final String? confirmError;
  final VoidCallback? onChanged;

  @override
  State<SignupStepTwo> createState() => _SignupStepTwoState();
}

class _SignupStepTwoState extends State<SignupStepTwo> {
  bool _obscurePassword = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    widget.passwordController.addListener(_onChanged);
    widget.confirmController.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.passwordController.removeListener(_onChanged);
    widget.confirmController.removeListener(_onChanged);
    super.dispose();
  }

  // Rebuild for the live strength bar, and let the parent re-run validation.
  void _onChanged() {
    setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final password = widget.passwordController.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Secure your account', style: AppTypography.title),
        const SizedBox(height: 6),
        Text('Choose a strong password.', style: AppTypography.body),
        const SizedBox(height: 24),
        AppTextField(
          controller: widget.passwordController,
          label: 'Password',
          hint: 'Create a password',
          prefixIcon: LucideIcons.lock,
          obscureText: _obscurePassword,
          autofillHints: const [AutofillHints.newPassword],
          errorText: widget.passwordError,
          suffix: _EyeToggle(
            obscured: _obscurePassword,
            onTap: () => setState(() => _obscurePassword = !_obscurePassword),
          ),
        ),
        const SizedBox(height: 12),
        PasswordStrengthBar(password: password),
        const SizedBox(height: 16),
        AppTextField(
          controller: widget.confirmController,
          label: 'Confirm Password',
          hint: 'Re-enter your password',
          prefixIcon: LucideIcons.lock,
          obscureText: _obscureConfirm,
          autofillHints: const [AutofillHints.newPassword],
          errorText: widget.confirmError,
          suffix: _EyeToggle(
            obscured: _obscureConfirm,
            onTap: () => setState(() => _obscureConfirm = !_obscureConfirm),
          ),
        ),
      ],
    );
  }
}

class _EyeToggle extends StatelessWidget {
  const _EyeToggle({required this.obscured, required this.onTap});

  final bool obscured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: obscured ? 'Show password' : 'Hide password',
      icon: Icon(
        obscured ? LucideIcons.eyeOff : LucideIcons.eye,
        color: AppColors.textLight,
        size: 20,
      ),
    );
  }
}
