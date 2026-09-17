import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../analytics/presentation/widgets/period_selector.dart';
import '../../data/vitals_mock.dart';
// LIVE: latest HR/HRV value comes from VitalsRepository; mock provides the
// trend series, healthy range and recent-readings presentation.
import '../../data/vitals_repository.dart';
import '../widgets/simple_line_chart.dart';
import '../widgets/vital_range_bar.dart';

/// Reusable detail screen for any [VitalType] — heart rate, sleep or HRV.
class VitalDetailScreen extends StatelessWidget {
  const VitalDetailScreen({super.key, required this.type, this.load});

  final VitalType type;

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<LatestVitals> Function()? load;

  @override
  Widget build(BuildContext context) {
    final loader = load ?? VitalsRepository.instance.latest;
    return Scaffold(
      body: AsyncLoader<LatestVitals>(
        load: loader,
        builder: (context, latest) =>
            _VitalDetailContent(type: type, latest: latest),
      ),
    );
  }
}

class _VitalDetailContent extends StatefulWidget {
  const _VitalDetailContent({required this.type, required this.latest});

  final VitalType type;
  final LatestVitals latest;

  @override
  State<_VitalDetailContent> createState() => _VitalDetailContentState();
}

class _VitalDetailContentState extends State<_VitalDetailContent> {
  ChartPeriod _period = ChartPeriod.week;

  /// Sample card for the type, with the live latest value injected for HR/HRV
  /// (isDemo:false). The historical series below is always sample data — the
  /// trend chart carries its own Demo badge regardless of the current value.
  VitalSign _vital() {
    final base = VitalsMock.byType(widget.type);
    return switch (widget.type) {
      VitalType.heartRate when widget.latest.hrValue != null =>
        base.copyWith(value: widget.latest.hrValue!, isDemo: false),
      VitalType.hrv when widget.latest.hrvRmssd != null =>
        base.copyWith(value: widget.latest.hrvRmssd!, isDemo: false),
      _ => base,
    };
  }

  @override
  Widget build(BuildContext context) {
    final vital = _vital();
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          GradientHeader(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GradientHeader.iconButton(
                        icon: LucideIcons.chevronLeft,
                        onTap: () => Navigator.pop(context),
                        label: 'Back',
                      ),
                      const SizedBox(width: 14),
                      Hero(
                        tag: 'vital-emoji-${widget.type.name}',
                        child: Text(
                          vital.emoji,
                          style: const TextStyle(fontSize: 22),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          vital.title,
                          style: AppTypography.title.copyWith(
                            color: AppColors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (vital.isDemo) ...[
                        const SizedBox(width: 8),
                        const DemoBadge(),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          vital.valueLabel,
                          style: AppTypography.displayScore.copyWith(
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          vital.unit,
                          style: AppTypography.title.copyWith(
                            color: AppColors.lavender,
                          ),
                        ),
                        const SizedBox(width: 12),
                        _StatusChip(
                          label: vital.statusLabel,
                          color: vital.status.color,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: ResponsiveContent(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Trend',
                                        style: AppTypography.title,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const DemoBadge(),
                                  ],
                                ),
                              ),
                              PeriodSelector(
                                selected: _period,
                                onChanged: (p) => setState(() => _period = p),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            child: SimpleLineChart(
                              key: ValueKey(_period),
                              values: vital.seriesFor(_period),
                              unit: vital.unit,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Normal Range', style: AppTypography.title),
                          const SizedBox(height: 16),
                          VitalRangeBar(
                            value: vital.value,
                            low: vital.normalLow,
                            high: vital.normalHigh,
                            markerColor: vital.status.color,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Row(
                      children: [
                        Expanded(child: SectionTitle(title: 'Recent Readings')),
                        SizedBox(width: 8),
                        DemoBadge(),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          for (var i = 0; i < vital.recent.length; i++) ...[
                            _ReadingRow(
                              reading: vital.recent[i],
                              unit: vital.unit,
                            ),
                            if (i < vital.recent.length - 1)
                              Divider(height: 1, color: AppColors.border),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      color: AppColors.tealLight,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            LucideIcons.info,
                            color: AppColors.tealDark,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(vital.note, style: AppTypography.body),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: bottomInset + 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow({required this.reading, required this.unit});

  final VitalReading reading;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(reading.label, style: AppTypography.body),
          Text(
            '${reading.value % 1 == 0 ? reading.value.toStringAsFixed(0) : reading.value.toStringAsFixed(1)} $unit',
            style: AppTypography.cardTitle.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
