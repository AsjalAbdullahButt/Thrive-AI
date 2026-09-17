import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_gradients.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../data/medical_history_store.dart';
import '../../models/medical_event.dart';
import '../widgets/history_tabs.dart';
import '../widgets/medical_filter_sheet.dart';
import '../widgets/timeline_item.dart';

/// Medical history timeline with category tabs and a filter sheet.
/// Local-only, backend integration deferred: records are read from the
/// on-device [MedicalHistoryStore], never from a fabricated dataset.
class MedicalHistoryScreen extends StatefulWidget {
  const MedicalHistoryScreen({super.key});

  @override
  State<MedicalHistoryScreen> createState() => _MedicalHistoryScreenState();
}

class _MedicalHistoryScreenState extends State<MedicalHistoryScreen> {
  MedicalCategory? _category;
  MedicalRange _range = MedicalRange.allTime;

  Future<void> _openFilter() async {
    final result = await MedicalFilterSheet.show(
      context,
      category: _category,
      range: _range,
    );
    if (!mounted || result == null) return;
    setState(() {
      _category = result.$1;
      _range = result.$2;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AsyncLoader<List<MedicalEvent>>(
        load: MedicalHistoryStore.instance.readAll,
        loadingBuilder: (context) => const _MedicalHistorySkeleton(),
        builder: (context, all) => _MedicalHistoryContent(
          all: all,
          category: _category,
          range: _range,
          onCategoryChanged: (c) => setState(() => _category = c),
          onRangeCleared: () => setState(() => _range = MedicalRange.allTime),
          onOpenFilter: _openFilter,
        ),
      ),
    );
  }
}

class _MedicalHistoryContent extends StatelessWidget {
  const _MedicalHistoryContent({
    required this.all,
    required this.category,
    required this.range,
    required this.onCategoryChanged,
    required this.onRangeCleared,
    required this.onOpenFilter,
  });

  final List<MedicalEvent> all;
  final MedicalCategory? category;
  final MedicalRange range;
  final ValueChanged<MedicalCategory?> onCategoryChanged;
  final VoidCallback onRangeCleared;
  final VoidCallback onOpenFilter;

  @override
  Widget build(BuildContext context) {
    final events = MedicalHistoryStore.filtered(
      all,
      category: category,
      range: range,
      now: DateTime.now(),
    );
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          GradientHeader(
            gradient: AppGradients.tealNavyHeader,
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
                    'Medical History',
                    style: AppTypography.title.copyWith(
                      color: AppColors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                GradientHeader.iconButton(
                  icon: LucideIcons.filter,
                  onTap: onOpenFilter,
                  label: 'Filter records',
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HistoryTabs(selected: category, onChanged: onCategoryChanged),
                  if (range != MedicalRange.allTime) ...[
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _ActiveRangeChip(
                        label: range.label,
                        onClear: onRangeCleared,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (events.isEmpty)
                    const _EmptyState()
                  else
                    Column(
                      children: [
                        for (var i = 0; i < events.length; i++)
                          TimelineItem(
                            event: events[i],
                            isLast: i == events.length - 1,
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.medicalEventDetail,
                              arguments: events[i],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while the on-device store loads: header chrome + tab-row shape +
/// three timeline-row shapes matching [TimelineItem], instead of a spinner.
class _MedicalHistorySkeleton extends StatelessWidget {
  const _MedicalHistorySkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          const GradientHeader(
            gradient: AppGradients.tealNavyHeader,
            child: SkeletonLoader.onDark(width: 160, height: 20),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      SkeletonLoader(
                        width: 70,
                        height: 30,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      SizedBox(width: 8),
                      SkeletonLoader(
                        width: 70,
                        height: 30,
                        borderRadius: AppRadii.pillRadius,
                      ),
                      SizedBox(width: 8),
                      SkeletonLoader(
                        width: 90,
                        height: 30,
                        borderRadius: AppRadii.pillRadius,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  for (var i = 0; i < 3; i++) ...[
                    _timelineRowSkeleton(),
                    if (i < 2) const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timelineRowSkeleton() {
    return const IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 6),
            child: SkeletonLoader.circle(size: 16),
          ),
          SizedBox(width: 14),
          Expanded(
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SkeletonLoader.circle(size: 20),
                      SizedBox(width: 10),
                      Expanded(child: SkeletonLoader(width: 120, height: 14)),
                    ],
                  ),
                  SizedBox(height: 8),
                  SkeletonLoader(width: 80, height: 10),
                  SizedBox(height: 8),
                  SkeletonLoader(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActiveRangeChip extends StatelessWidget {
  const _ActiveRangeChip({required this.label, required this.onClear});

  final String label;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
      decoration: BoxDecoration(
        color: AppColors.tealLight,
        borderRadius: BorderRadius.circular(50),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTypography.caption.copyWith(
              color: AppColors.tealDark,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          Semantics(
            button: true,
            label: 'Clear date range filter',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onClear,
              child: const Icon(
                LucideIcons.x,
                size: 14,
                color: AppColors.tealDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.tealLight,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              LucideIcons.fileText,
              color: AppColors.tealDark,
              size: 30,
            ),
          ),
          const SizedBox(height: 16),
          Text('No records found', style: AppTypography.title),
          const SizedBox(height: 6),
          Text(
            'Try adjusting your filters.',
            style: AppTypography.body,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
