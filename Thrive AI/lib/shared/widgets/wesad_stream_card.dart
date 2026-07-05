import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../features/vitals/data/wesad_stream_controller.dart';
import 'app_card.dart';

/// Live readout for the WESAD replay stream: the latest model-inferred stress
/// state, sample count, and an explicit "simulated" label (honesty by design).
class WesadStreamCard extends StatelessWidget {
  const WesadStreamCard({super.key, required this.controller});

  final WesadStreamController controller;

  Color _stateColor(String state) => switch (state) {
    'stressed' => AppColors.warning,
    'amused' => AppColors.success,
    'calm' => AppColors.teal,
    _ => AppColors.textSub,
  };

  @override
  Widget build(BuildContext context) {
    final latest = controller.latest;
    final state = latest?.stressState ?? 'measuring';
    final pct = latest != null
        ? '${(latest.estimatedStress * 100).round()}%'
        : '—';

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (controller.streaming)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(AppColors.teal),
                  ),
                )
              else
                const Icon(
                  LucideIcons.activity,
                  size: 16,
                  color: AppColors.teal,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  controller.streaming ? 'Measuring…' : 'Stream complete',
                  style: AppTypography.cardTitle,
                ),
              ),
              Text('${controller.sampled} samples', style: AppTypography.caption),
            ],
          ),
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
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                LucideIcons.info,
                size: 13,
                color: AppColors.textLight,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Simulated sensor stream (WESAD replay)',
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
        ],
      ),
    );
  }
}
