import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/ble_heart_rate_card.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/wesad_stream_card.dart';
import '../../../vitals/data/ble/ble_heart_rate_controller.dart';
import '../../../vitals/data/wesad_stream_controller.dart';

/// Wearable onboarding. "Connect Device" attempts a real BLE connection to a
/// nearby Heart Rate Service (0x180D) peripheral (generic BLE HR straps, Wear
/// OS devices — NOT a real Apple Watch, which doesn't expose HR over BLE to
/// third-party apps). "Demo Mode" streams a labelled WESAD replay through the
/// real ML estimate endpoint instead, so the app's dashboard/vitals reflect
/// genuine model output without a physical device.
class ConnectDeviceScreen extends StatefulWidget {
  const ConnectDeviceScreen({super.key});

  @override
  State<ConnectDeviceScreen> createState() => _ConnectDeviceScreenState();
}

class _ConnectDeviceScreenState extends State<ConnectDeviceScreen> {
  final WesadStreamController _stream = WesadStreamController();
  final BleHeartRateController _ble = BleHeartRateController();

  @override
  void dispose() {
    _stream.dispose();
    _ble.dispose();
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
    await _ble.stop();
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
                    label: 'Back',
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
                  listenable: Listenable.merge([_ble, _stream]),
                  builder: (context, _) {
                    final bleEngaged =
                        _ble.phase != BleConnectionPhase.idle &&
                        _ble.phase != BleConnectionPhase.disconnected;
                    final wesadActive = _stream.streaming || _stream.latest != null;
                    final finished = _ble.streaming || wesadActive;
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
                          'Wearable Device',
                          textAlign: TextAlign.center,
                          style: AppTypography.title,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'We use heart rate and HRV to detect stress and '
                          'tailor recommendations. Works with generic BLE '
                          'heart-rate straps and Wear OS watches — a real '
                          'Apple Watch can’t share heart rate with '
                          'third-party apps over Bluetooth.',
                          textAlign: TextAlign.center,
                          style: AppTypography.body,
                        ),
                        const SizedBox(height: 24),
                        if (bleEngaged)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: BleHeartRateCard(controller: _ble),
                          )
                        else if (wesadActive) ...[
                          if (_stream.error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                _stream.error!,
                                textAlign: TextAlign.center,
                                style: AppTypography.body.copyWith(
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 20),
                            child: WesadStreamCard(controller: _stream),
                          ),
                        ],
                        if (finished)
                          PrimaryButton(
                            label: 'Finish & continue',
                            leadingIcon: LucideIcons.check,
                            onPressed: _finish,
                          )
                        else if (bleEngaged)
                          OutlineButton(
                            label: 'Cancel',
                            color: AppColors.danger,
                            onPressed: _ble.stop,
                          )
                        else ...[
                          PrimaryButton(
                            label: 'Connect Device',
                            leadingIcon: LucideIcons.watch,
                            onPressed: _ble.connect,
                          ),
                          const SizedBox(height: 12),
                          OutlineButton(
                            label: 'Demo Mode (simulated data)',
                            onPressed: _stream.start,
                          ),
                        ],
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
