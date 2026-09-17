import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/validation/validators.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../data/email_auth_service.dart';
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
  bool _loading = false;

  // Inline validation state (populated on submit, then live thereafter).
  bool _submittedStep0 = false;
  bool _submittedStep1 = false;
  String? _nameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;
  String? _ageError;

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

  bool _validateStep0() {
    setState(() {
      _nameError = Validators.name(_nameController.text);
      _emailError = Validators.email(_emailController.text);
    });
    return _nameError == null && _emailError == null;
  }

  bool _validateStep1() {
    setState(() {
      _passwordError = Validators.password(_passwordController.text);
      _confirmError = Validators.confirmPassword(
        _confirmController.text,
        _passwordController.text,
      );
    });
    return _passwordError == null && _confirmError == null;
  }

  void _next() {
    final bool ok;
    if (_step == 0) {
      _submittedStep0 = true;
      ok = _validateStep0();
    } else if (_step == 1) {
      _submittedStep1 = true;
      ok = _validateStep1();
    } else {
      ok = true;
    }
    if (!ok) return;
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

  Future<void> _createAccount() async {
    setState(() => _ageError = Validators.ageOptional(_ageController.text));
    if (_ageError != null) return;
    if (!_terms) {
      _snack('Please accept the Terms to continue.');
      return;
    }

    setState(() => _loading = true);
    try {
      await EmailAuthService.instance.register(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        dateOfBirth: _dateOfBirthFromAge(_ageController.text),
        gender: _gender,
      );
      if (!mounted) return;
      unawaited(
        Navigator.pushReplacementNamed(context, AppRoutes.connectDevice),
      );
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// The form collects an age (13–120), but the backend's `UserCreate` schema
  /// stores `date_of_birth`, not age. Approximate it as today's date minus
  /// [age] years — precise to the year, which is all the form captures.
  DateTime? _dateOfBirthFromAge(String ageText) {
    final age = int.tryParse(ageText.trim());
    if (age == null) return null;
    final now = DateTime.now();
    return DateTime(now.year - age, now.month, now.day);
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
                  label: 'Back',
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
                    nameError: _nameError,
                    emailError: _emailError,
                    onChanged: () {
                      if (_submittedStep0) _validateStep0();
                    },
                  ),
                ),
                _StepBody(
                  child: SignupStepTwo(
                    passwordController: _passwordController,
                    confirmController: _confirmController,
                    passwordError: _passwordError,
                    confirmError: _confirmError,
                    onChanged: () {
                      if (_submittedStep1) _validateStep1();
                    },
                  ),
                ),
                _StepBody(
                  child: SignupStepThree(
                    ageController: _ageController,
                    ageError: _ageError,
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
                trailingIcon: _step < _lastStep ? LucideIcons.arrowRight : null,
                loading: _step == _lastStep && _loading,
                onPressed: _loading
                    ? null
                    : (_step < _lastStep ? _next : _createAccount),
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
