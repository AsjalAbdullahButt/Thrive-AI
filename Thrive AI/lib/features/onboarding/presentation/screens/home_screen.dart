import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../auth/data/auth_service.dart';
import '../widgets/feature_card.dart';

/// Landing / marketing screen — the entry point after splash.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = false;

  /// "Get Started Free" -> Google sign-in -> app JWT -> app shell.
  Future<void> _onGetStarted() async {
    setState(() => _loading = true);
    try {
      await GoogleAuthService.instance.signInWithGoogle();
      if (!mounted) return;
      unawaited(
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.mainShell,
          (route) => false,
        ),
      );
    } on GoogleSignInCanceled {
      // User dismissed the sheet — not an error, stay on the landing screen.
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Something went wrong with sign-in. Please try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.navy,
          content: Text(
            message,
            style: AppTypography.bodySmall.copyWith(color: AppColors.white),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(32),
              ),
              padding: EdgeInsets.fromLTRB(24, topInset + 48, 24, 44),
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: const BoxDecoration(
                      gradient: AppGradients.logoMark,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Text('🧠', style: TextStyle(fontSize: 40)),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Thrive AI',
                    style: AppTypography.h1.copyWith(color: AppColors.white),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your Mental Wellness Companion',
                    textAlign: TextAlign.center,
                    style: AppTypography.body.copyWith(
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FeatureCard(
                      emoji: '🧠',
                      title: 'AI Wellness Insights',
                      description: 'Personalized guidance from your data.',
                    ),
                    const SizedBox(height: 12),
                    const FeatureCard(
                      emoji: '⌚',
                      title: 'Wearable Sync',
                      description: 'Live vitals from your smartwatch.',
                    ),
                    const SizedBox(height: 12),
                    const FeatureCard(
                      emoji: '💊',
                      title: 'Medication Tracking',
                      description: 'Stay on top of your prescriptions.',
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: 'Get Started Free',
                      trailingIcon: LucideIcons.arrowRight,
                      loading: _loading,
                      onPressed: _loading ? null : _onGetStarted,
                    ),
                    const SizedBox(height: 12),
                    OutlineButton(
                      label: 'Sign In to Your Account',
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.login),
                    ),
                    SizedBox(height: bottomInset + 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
