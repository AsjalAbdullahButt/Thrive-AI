import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/ble_heart_rate_card.dart';
import '../../../../shared/widgets/confirm_dialog.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../../../shared/widgets/wesad_stream_card.dart';
import '../../../vitals/data/ble/ble_heart_rate_controller.dart';
import '../../../vitals/data/wesad_stream_controller.dart';
import '../../data/profile_static.dart';
import '../../models/wearable_device.dart';

/// Wearable status: a real BLE Heart Rate Service connection by default, with
/// the honest, explicitly-labelled WESAD-replay demo kept as an alternative.
class WearableDeviceScreen extends StatefulWidget {
  const WearableDeviceScreen({super.key});

  @override
  State<WearableDeviceScreen> createState() => _WearableDeviceScreenState();
}

class _WearableDeviceScreenState extends State<WearableDeviceScreen> {
  WearableDevice _device = ProfileStatic.device;
  final WesadStreamController _stream = WesadStreamController();
  final BleHeartRateController _ble = BleHeartRateController();

  @override
  void dispose() {
    _stream.dispose();
    _ble.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// "Sync Now" streams a labelled WESAD replay through the real ML estimate
  /// endpoint, so readings land in the backend and the dashboard updates.
  void _sync() => _stream.start();

  Future<void> _stopSync() async {
    await _stream.stop();
    if (!mounted) return;
    setState(() => _device = _device.copyWith(lastSync: 'Just now'));
    _snack('Vitals synced');
  }

  /// Default "Connect Device" action: attempt a real BLE connection to a
  /// nearby Heart Rate Service (0x180D) peripheral first.
  void _connectReal() => _ble.connect();

  Future<void> _disconnectReal() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Disconnect device?',
      message: 'You’ll stop syncing vitals until you reconnect.',
      confirmLabel: 'Disconnect',
      destructive: true,
    );
    if (!ok) return;
    await _ble.stop();
    if (!mounted) return;
    setState(() => _device = _device.copyWith(lastSync: 'Just now'));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              child: Row(
                children: [
                  GradientHeader.iconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => Navigator.pop(context),
                    label: 'Back',
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Wearable Device',
                      style: AppTypography.title.copyWith(
                        color: AppColors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const DemoBadge(),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        children: [
                          Container(
                            width: 96,
                            height: 96,
                            decoration: const BoxDecoration(
                              gradient: AppGradients.logoMark,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _device.emoji,
                              style: const TextStyle(fontSize: 46),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${_device.name} ${_device.model}',
                            style: AppTypography.title,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  (_device.connected
                                          ? AppColors.success
                                          : AppColors.textLight)
                                      .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Text(
                              _device.connected ? 'Connected' : 'Disconnected',
                              style: AppTypography.caption.copyWith(
                                color: _device.connected
                                    ? AppColors.tealDark
                                    : AppColors.textSub,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          _StatRow(
                            icon: LucideIcons.batteryCharging,
                            label: 'Battery',
                            value: '${_device.battery}%',
                          ),
                          Divider(height: 1, color: AppColors.border),
                          _StatRow(
                            icon: LucideIcons.refreshCw,
                            label: 'Last Sync',
                            value: _device.lastSync,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    ListenableBuilder(
                      listenable: Listenable.merge([_ble, _stream]),
                      builder: (context, _) {
                        final bleEngaged =
                            _ble.phase != BleConnectionPhase.idle &&
                            _ble.phase != BleConnectionPhase.disconnected;
                        if (bleEngaged) {
                          final canDisconnect = _ble.streaming;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              BleHeartRateCard(controller: _ble),
                              const SizedBox(height: 12),
                              OutlineButton(
                                label: canDisconnect ? 'Disconnect' : 'Cancel',
                                color: AppColors.danger,
                                onPressed: canDisconnect
                                    ? _disconnectReal
                                    : _ble.stop,
                              ),
                            ],
                          );
                        }
                        if (_stream.streaming || _stream.latest != null) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              WesadStreamCard(controller: _stream),
                              const SizedBox(height: 12),
                              PrimaryButton(
                                label: _stream.streaming
                                    ? 'Stop & sync'
                                    : 'Done',
                                leadingIcon: LucideIcons.check,
                                onPressed: _stopSync,
                              ),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            PrimaryButton(
                              label: 'Connect Device',
                              leadingIcon: LucideIcons.watch,
                              onPressed: _connectReal,
                            ),
                            const SizedBox(height: 12),
                            OutlineButton(
                              label: 'Demo Mode (simulated data)',
                              leadingIcon: LucideIcons.refreshCw,
                              onPressed: _sync,
                            ),
                          ],
                        );
                      },
                    ),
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

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textLight),
          const SizedBox(width: 12),
          Text(label, style: AppTypography.body),
          const Spacer(),
          Text(value, style: AppTypography.cardTitle.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}
