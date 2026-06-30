import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';

/// Compact vital summary used in the dashboard's three-up vitals row.
class VitalCard extends StatelessWidget {
  const VitalCard({super.key, required this.vital, required this.onTap});

  final VitalSign vital;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${vital.title}: ${vital.valueLabel} ${vital.unit}',
      excludeSemantics: true,
      child: AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(vital.emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  vital.valueLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.title.copyWith(fontSize: 20),
                ),
              ),
              const SizedBox(width: 2),
              Text(vital.unit, style: AppTypography.caption),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            vital.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(color: AppColors.textSub),
          ),
        ],
      ),
      ),
    );
  }
}
