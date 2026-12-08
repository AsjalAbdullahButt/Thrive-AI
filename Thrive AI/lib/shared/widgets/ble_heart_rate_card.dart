import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../features/vitals/data/ble/ble_heart_rate_controller.dart';
import 'app_card.dart';
import 'outline_button.dart';

/// Live readout for a real BLE heart-rate connection: connection phase,
/// latest model-inferred stress state, and an honest disclosure of which
/// features (if any) are a baseline placeholder rather than a live reading.
class BleHeartRateCard extends StatelessWidget {
  const BleHeartRateCard({super.key, required this.controller});

  final BleHeartRateController controller;

  Color _stateColor(String state) => switch (state) {
    'stressed' => AppColors.warning,
    'amused' => AppColors.success,
    'calm' => AppColors.teal,
    _ => AppColors.textSub,
  };

  String _phaseLabel(BleConnectionPhase phase) => switch (phase) {
    BleConnectionPhase.scanning => 'Scanning for a heart-rate device…',
    BleConnectionPhase.connecting => 'Connecting…',
    BleConnectionPhase.connected => 'Connected — receiving heart rate',
    BleConnectionPhase.noData => 'Connected, waiting for a reading…',
    BleConnectionPhase.noHeartRateService => 'No heart-rate service on this device',
    BleConnectionPhase.noDevicesFound => 'No devices found nearby',
    BleConnectionPhase.permissionDenied => 'Bluetooth permission denied',
    BleConnectionPhase.unsupported => 'Bluetooth LE not supported on this device',
    BleConnectionPhase.disconnected => 'Disconnected',
    BleConnectionPhase.idle => 'Not connected',
  };

  @override
  Widget build(BuildContext context) {
    final latest = controller.latest;
    final phase = controller.phase;
    final isBusy =
        phase == BleConnectionPhase.scanning || phase == BleConnectionPhase.connecting;
    final state = latest?.stressState ?? 'measuring';
    final pct = latest != null ? '${(latest.estimatedStress * 100).round()}%' : '—';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isBusy || phase == BleConnectionPhase.noData)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.teal),
                  ),
                )
              else
                Icon(
                  phase == BleConnectionPhase.connected
                      ? LucideIcons.bluetoothConnected
                      : LucideIcons.bluetooth,
                  size: 16,
                  color: phase == BleConnectionPhase.connected
                      ? AppColors.teal
                      : AppColors.textLight,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_phaseLabel(phase), style: AppTypography.cardTitle),
              ),
              if (controller.sampled > 0)
                Text('${controller.sampled} samples', style: AppTypography.caption),
            ],
          ),
          if (controller.deviceName != null && controller.deviceName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(controller.deviceName!, style: AppTypography.caption),
          ],
          if (latest != null) ...[
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  pct,
                  style: AppTypography.displayScore.copyWith(
                    fontSize: 30,
                    color: _stateColor(state),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _stateColor(state).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Text(
                    state,
                    style: AppTypography.caption.copyWith(
                      color: _stateColor(state),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(LucideIcons.info, size: 13, color: AppColors.textLight),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Live heart rate from your device'
                  '${controller.usingHrvPlaceholder ? ' • HRV not sent by this device, using a baseline placeholder' : ''}'
                  '${controller.usingEdaPlaceholder ? ' • EDA not available over Bluetooth, using a baseline placeholder' : ''}',
                  style: AppTypography.caption,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Directional wellness estimate — not a medical diagnosis.',
            style: AppTypography.caption.copyWith(color: AppColors.textLight),
          ),
          if (controller.error != null) ...[
            const SizedBox(height: 12),
            Text(
              controller.error!,
              style: AppTypography.caption.copyWith(color: AppColors.danger),
            ),
          ],
          if (phase == BleConnectionPhase.permissionDenied) ...[
            const SizedBox(height: 12),
            OutlineButton(
              label: 'Open Settings',
              leadingIcon: LucideIcons.settings,
              onPressed: controller.openSettings,
            ),
          ],
        ],
      ),
    );
  }
}
