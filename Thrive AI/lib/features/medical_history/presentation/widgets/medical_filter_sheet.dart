import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/outline_button.dart';
import '../../../../shared/widgets/primary_button.dart';
import '../../models/medical_event.dart';

/// Bottom sheet to filter the medical timeline by category and date range.
/// Returns the chosen `(category, range)` pair via [show].
class MedicalFilterSheet extends StatefulWidget {
  const MedicalFilterSheet({
    super.key,
    required this.initialCategory,
    required this.initialRange,
  });

  final MedicalCategory? initialCategory;
  final MedicalRange initialRange;

  static Future<(MedicalCategory?, MedicalRange)?> show(
    BuildContext context, {
    required MedicalCategory? category,
    required MedicalRange range,
  }) {
    return showModalBottomSheet<(MedicalCategory?, MedicalRange)>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          MedicalFilterSheet(initialCategory: category, initialRange: range),
    );
  }

  @override
  State<MedicalFilterSheet> createState() => _MedicalFilterSheetState();
}

class _MedicalFilterSheetState extends State<MedicalFilterSheet> {
  late MedicalCategory? _category = widget.initialCategory;
  late MedicalRange _range = widget.initialRange;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Filter History', style: AppTypography.title),
              const SizedBox(height: 20),
              Text('CATEGORY', style: AppTypography.label),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _Chip(
                    label: 'All',
                    selected: _category == null,
                    onTap: () => setState(() => _category = null),
                  ),
                  for (final c in MedicalCategory.values)
                    _Chip(
                      label: c.label,
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              Text('DATE RANGE', style: AppTypography.label),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final r in MedicalRange.values)
                    _Chip(
                      label: r.label,
                      selected: _range == r,
                      onTap: () => setState(() => _range = r),
                    ),
                ],
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(
                    child: OutlineButton(
                      label: 'Reset',
                      color: AppColors.slate,
                      onPressed: () => setState(() {
                        _category = null;
                        _range = MedicalRange.allTime;
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Apply',
                      onPressed: () =>
                          Navigator.pop(context, (_category, _range)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.teal : AppColors.bodyBg,
          borderRadius: AppRadii.pillRadius,
          border: Border.all(
            color: selected ? AppColors.teal : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTypography.bodySmall.copyWith(
            color: selected ? AppColors.white : AppColors.textSub,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
