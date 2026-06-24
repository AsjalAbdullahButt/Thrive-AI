import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/loading_overlay.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';

/// Mock wearable pairing shown after sign-up completes.
class ConnectDeviceScreen extends StatefulWidget {
  const ConnectDeviceScreen({super.key});

  @override
  State<ConnectDeviceScreen> createState() => _ConnectDeviceScreenState();
}

class _ConnectDeviceScreenState extends State<ConnectDeviceScreen> {
  bool _connecting = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _enterApp() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.mainShell,
      (route) => false,
    );
  }

  void _connect() {
    setState(() => _connecting = true);
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) _enterApp();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: LoadingOverlay(
        isLoading: _connecting,
        message: 'Pairing with Apple Watch…',
        child: SingleChildScrollView(
          child: Column(
            children: [
              GradientHeader(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GradientHeader.iconButton(
                      icon: LucideIcons.chevronLeft,
                      onTap: () => Navigator.pop(context),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Connect Your Wearable',
                      style: AppTypography.h1.copyWith(color: AppColors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Sync live vitals to power your insights.',
                      style: AppTypography.body.copyWith(
                        color: AppColors.lavender,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 36, 20, 0),
                child: ResponsiveContent(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 132,
                          height: 132,
                          decoration: const BoxDecoration(
                            gradient: AppGradients.logoMark,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            '⌚',
                            style: TextStyle(fontSize: 60),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Apple Watch',
                        textAlign: TextAlign.center,
                        style: AppTypography.title,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'We use heart rate, sleep and HRV to detect stress and tailor recommendations.',
                        textAlign: TextAlign.center,
                        style: AppTypography.body,
                      ),
                      const SizedBox(height: 32),
                      PrimaryButton(
                        label: 'Connect Apple Watch',
                        leadingIcon: LucideIcons.watch,
                        onPressed: _connect,
                      ),
                      const SizedBox(height: 12),
                      OutlineButton(
                        label: 'Skip for now',
                        color: AppColors.slate,
                        onPressed: _enterApp,
                      ),
                      SizedBox(height: bottomInset + 24),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
