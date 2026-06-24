import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../widgets/signup_step_one.dart';
import '../widgets/signup_step_three.dart';
import '../widgets/signup_step_two.dart';
import '../widgets/step_indicator.dart';

/// Three-step account creation flow driven by a [PageView].
class SignupFlowScreen extends StatefulWidget {
  const SignupFlowScreen({super.key});

  @override
  State<SignupFlowScreen> createState() => _SignupFlowScreenState();
}

class _SignupFlowScreenState extends State<SignupFlowScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  final _ageController = TextEditingController();

  int _step = 0;
  String? _gender;
  bool _terms = false;

  static const _lastStep = 2;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool _validateCurrentStep() {
    if (_step == 0) {
      if (_nameController.text.trim().isEmpty ||
          _emailController.text.trim().isEmpty) {
        _snack('Please enter your name and email.');
        return false;
      }
    } else if (_step == 1) {
      if (_passwordController.text.isEmpty) {
        _snack('Please choose a password.');
        return false;
      }
      if (_passwordController.text != _confirmController.text) {
        _snack('Passwords do not match.');
        return false;
      }
    }
    return true;
  }

  void _next() {
    if (!_validateCurrentStep()) return;
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _back() {
    if (_step > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      Navigator.pop(context);
    }
  }

  void _createAccount() {
    if (!_terms) {
      _snack('Please accept the Terms to continue.');
      return;
    }
    Navigator.pushReplacementNamed(context, AppRoutes.connectDevice);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: Column(
        children: [
          GradientHeader(
            gradient: AppGradients.tealNavyHeader,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GradientHeader.iconButton(
                  icon: LucideIcons.chevronLeft,
                  onTap: _back,
                ),
                const SizedBox(height: 20),
                Text(
                  'Create Account',
                  style: AppTypography.h1.copyWith(color: AppColors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  'Step ${_step + 1} of ${_lastStep + 1}',
                  style: AppTypography.body.copyWith(color: AppColors.lavender),
                ),
                const SizedBox(height: 20),
                StepIndicator(currentStep: _step, totalSteps: _lastStep + 1),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (i) => setState(() => _step = i),
              children: [
                _StepBody(
                  child: SignupStepOne(
                    nameController: _nameController,
                    emailController: _emailController,
                  ),
                ),
                _StepBody(
                  child: SignupStepTwo(
                    passwordController: _passwordController,
                    confirmController: _confirmController,
                  ),
                ),
                _StepBody(
                  child: SignupStepThree(
                    ageController: _ageController,
                    selectedGender: _gender,
                    onGenderChanged: (g) => setState(() => _gender = g),
                    termsAccepted: _terms,
                    onTermsChanged: (v) => setState(() => _terms = v),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 16),
            child: ResponsiveContent(
              child: PrimaryButton(
                label: _step < _lastStep ? 'Continue' : 'Create Account',
                trailingIcon:
                    _step < _lastStep ? LucideIcons.arrowRight : null,
                onPressed: _step < _lastStep ? _next : _createAccount,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepBody extends StatelessWidget {
  const _StepBody({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
      child: ResponsiveContent(child: child),
    );
  }
}
