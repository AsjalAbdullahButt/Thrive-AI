import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/wesad_stream_card.dart';
import '../../../vitals/data/wesad_stream_controller.dart';

/// Wearable onboarding. The "Connect" action starts a session and streams a
/// labelled WESAD replay through the real ML estimate endpoint, so the app's
/// dashboard/vitals reflect genuine model output. (There is no real wearable;
/// this is an honest, in-app-labelled simulation suitable for the demo.)
class ConnectDeviceScreen extends StatefulWidget {
  const ConnectDeviceScreen({super.key});

  @override
  State<ConnectDeviceScreen> createState() => _ConnectDeviceScreenState();
}

class _ConnectDeviceScreenState extends State<ConnectDeviceScreen> {
  final WesadStreamController _stream = WesadStreamController();

  @override
  void dispose() {
    _stream.dispose();
    super.dispose();
  }

  void _enterApp() {
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.mainShell,
      (route) => false,
    );
  }

  Future<void> _finish() async {
    await _stream.stop();
    if (mounted) _enterApp();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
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
                child: ListenableBuilder(
                  listenable: _stream,
                  builder: (context, _) {
                    final streaming = _stream.streaming;
                    return Column(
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
                          'We use heart rate and HRV to detect stress and '
                          'tailor recommendations.',
                          textAlign: TextAlign.center,
                          style: AppTypography.body,
                        ),
                        const SizedBox(height: 24),
                        if (_stream.error != null && !streaming) ...[
                          Text(
                            _stream.error!,
                            textAlign: TextAlign.center,
                            style: AppTypography.body.copyWith(
                              color: AppColors.danger,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (streaming || _stream.latest != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: WesadStreamCard(controller: _stream),
                          ),
                        if (streaming)
                          PrimaryButton(
                            label: 'Finish & continue',
                            leadingIcon: LucideIcons.check,
                            onPressed: _finish,
                          )
                        else
                          PrimaryButton(
                            label: 'Connect Apple Watch',
                            leadingIcon: LucideIcons.watch,
                            onPressed: () => _stream.start(),
                          ),
                        const SizedBox(height: 12),
                        OutlineButton(
                          label: 'Skip for now',
                          color: AppColors.slate,
                          onPressed: _enterApp,
                        ),
                        SizedBox(height: bottomInset + 24),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
