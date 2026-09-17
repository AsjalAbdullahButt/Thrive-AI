import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/demo_badge.dart';

/// A tappable row summarizing a vital sign in the vitals tab.
class VitalListTile extends StatelessWidget {
  const VitalListTile({super.key, required this.vital, required this.onTap});

  final VitalSign vital;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${vital.title}: ${vital.valueLabel} ${vital.unit}, ${vital.statusLabel}',
      excludeSemantics: true,
      child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Hero(
            tag: 'vital-emoji-${vital.type.name}',
            child: Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.tealLight,
                borderRadius: AppRadii.smallRadius,
              ),
              alignment: Alignment.center,
              child: Text(vital.emoji, style: const TextStyle(fontSize: 24)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        vital.title,
                        style: AppTypography.cardTitle.copyWith(fontSize: 14),
                      ),
                    ),
                    if (vital.isDemo) ...[
                      const SizedBox(width: 6),
                      const DemoBadge(),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: vital.status.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      vital.statusLabel,
                      style: AppTypography.caption.copyWith(
                        color: vital.status.color,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(vital.valueLabel, style: AppTypography.title),
              const SizedBox(width: 3),
              Text(vital.unit, style: AppTypography.caption),
            ],
          ),
          const SizedBox(width: 8),
          Icon(
            LucideIcons.chevronRight,
            color: AppColors.textLight,
            size: 20,
          ),
        ],
      ),
      ),
    );
  }
}
