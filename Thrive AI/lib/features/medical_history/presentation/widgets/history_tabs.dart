import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/medical_event.dart';

/// Category tabs for the medical timeline. A null value represents "All".
class HistoryTabs extends StatelessWidget {
  const HistoryTabs({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final MedicalCategory? selected;
  final ValueChanged<MedicalCategory?> onChanged;

  static const List<(String, MedicalCategory?)> _tabs = [
    ('All', null),
    ('Mental', MedicalCategory.mental),
    ('Physical', MedicalCategory.physical),
    ('Meds', MedicalCategory.medication),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (label, category) in _tabs)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: GestureDetector(
                onTap: () => onChanged(category),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: selected == category
                        ? AppColors.teal
                        : AppColors.white,
                    borderRadius: AppRadii.pillRadius,
                    border: Border.all(
                      color: selected == category
                          ? AppColors.teal
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    label,
                    style: AppTypography.cardTitle.copyWith(
                      color: selected == category
                          ? AppColors.white
                          : AppColors.textSub,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
