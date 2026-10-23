import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radii.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../data/analytics_mock.dart';
// LIVE: AnalyticsRepository derives trends from /dashboard + /sessions.
import '../../data/analytics_repository.dart';
import '../../models/trend_point.dart';
import '../widgets/metric_summary_card.dart';
import '../widgets/period_selector.dart';
import '../widgets/trend_chart.dart';

/// Trends screen — period-switchable wellness chart with metric summaries.
/// Week is the live 7-day stress series; month/quarter are real weekly
/// averages derived from session history (AnalyticsRepository) when there's
/// enough of it, falling back to a demo-badged mock series otherwise. Sleep
/// has no backend source at all yet and always carries the badge.
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, this.load});

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<AnalyticsData> Function()? load;

  @override
  Widget build(BuildContext context) {
    final loader = load ?? AnalyticsRepository.instance.fetch;
    return Scaffold(
      body: AsyncLoader<AnalyticsData>(
        load: loader,
        loadingBuilder: (context) => const _AnalyticsSkeleton(),
        builder: (context, data) => _AnalyticsContent(data: data),
      ),
    );
  }
}

/// Shown while [AnalyticsData] loads: header + a chart-shaped bar cluster +
/// three metric-card shapes, instead of a spinner.
class _AnalyticsSkeleton extends StatelessWidget {
  const _AnalyticsSkeleton();

  static const _barHeights = [70.0, 110.0, 90.0, 140.0, 100.0, 130.0, 80.0];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          GradientHeader(
            child: Row(
              children: [
                GradientHeader.iconButton(
                  icon: LucideIcons.chevronLeft,
                  onTap: () {},
                  label: 'Back',
                ),
                const SizedBox(width: 14),
                Text(
                  'Analytics',
                  style: AppTypography.title.copyWith(color: AppColors.white),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: SkeletonLoader(
                      width: 220,
                      height: 36,
                      borderRadius: AppRadii.pillRadius,
                    ),
                  ),
                  const SizedBox(height: 22),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SkeletonLoader(width: 120, height: 16),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 170,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final h in _barHeights) ...[
                                Expanded(
                                  child: SkeletonLoader(height: h),
                                ),
                                if (h != _barHeights.last)
                                  const SizedBox(width: 8),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  const SectionTitle(title: 'Breakdown'),
                  const SizedBox(height: 12),
                  for (var i = 0; i < 3; i++) ...[
                    _metricCardSkeleton(),
                    if (i < 2) const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricCardSkeleton() {
    return const AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLoader(width: 80, height: 14),
                SizedBox(height: 10),
                SkeletonLoader(width: 50, height: 20),
              ],
            ),
          ),
          SkeletonLoader(width: 60, height: 32),
        ],
      ),
    );
  }
}

class _AnalyticsContent extends StatefulWidget {
  const _AnalyticsContent({required this.data});

  final AnalyticsData data;

  @override
  State<_AnalyticsContent> createState() => _AnalyticsContentState();
}

class _AnalyticsContentState extends State<_AnalyticsContent> {
  ChartPeriod _period = ChartPeriod.week;

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// Live week stress points (0-100), only for days that actually have readings.
  List<TrendPoint> _liveStressWeek() {
    final pts = <TrendPoint>[];
    for (final d in widget.data.weeklySeries) {
      final s = d.avgStress;
      if (s == null) continue;
      pts.add(
        TrendPoint(
          label: _weekdays[d.day.weekday - 1],
          value: s.clamp(0.0, 1.0) * 100,
        ),
      );
    }
    return pts;
  }

  /// Real stress points for `period`, or null when there isn't enough live
  /// data to show one (week with no readings yet, month/quarter with too
  /// little session history) — the caller falls back to the mock series.
  List<TrendPoint>? _realStressPoints(ChartPeriod period) {
    switch (period) {
      case ChartPeriod.week:
        final live = _liveStressWeek();
        return live.isEmpty ? null : live;
      case ChartPeriod.month:
        return widget.data.monthlyStressSeries;
      case ChartPeriod.quarter:
        return widget.data.quarterlyStressSeries;
    }
  }

  bool _hasRealDataFor(ChartPeriod period) => _realStressPoints(period) != null;

  List<TrendPoint> _stressPoints(ChartPeriod period) =>
      _realStressPoints(period) ?? AnalyticsMock.stress(period);

  List<TrendPoint> _wellnessPoints(ChartPeriod period) {
    final real = _realStressPoints(period);
    if (real != null) {
      return [
        for (final p in real) TrendPoint(label: p.label, value: 100 - p.value),
      ];
    }
    return AnalyticsMock.wellness(period);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final data = widget.data;

    final liveStress = data.avgWeeklyStress; // 0..1 or null
    // The Trend chart + Wellness/Stress cards are live only when the
    // selected period has real data behind it (see _realStressPoints).
    final trendIsDemo = !_hasRealDataFor(_period);
    // With no live reading behind a demo-badged card, show the latest sample
    // value rather than a dash.
    final sampleStress = AnalyticsMock.stress(_period).last.value;
    final sampleWellness = AnalyticsMock.wellness(_period).last.value;
    final stressValue = liveStress != null
        ? (liveStress * 100).round().toString()
        : trendIsDemo
        ? sampleStress.round().toString()
        : '—';
    final wellnessValue = liveStress != null
        ? (100 - (liveStress * 100).round()).toString()
        : trendIsDemo
        ? sampleWellness.round().toString()
        : '—';

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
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
                    'Analytics',
                    style: AppTypography.title.copyWith(color: AppColors.white),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 24),
            child: ResponsiveContent(
              // Wider cap on tablet so the chart and breakdown cards have
              // room to sit side by side instead of being squeezed into the
              // phone-oriented default.
              maxWidth: context.isTablet ? 900 : Breakpoints.contentMaxWidth,
              // No sessions or readings yet: show the sample trends, with
              // their Demo badges, rather than an empty screen.
              child: _buildData(
                context,
                trendIsDemo: trendIsDemo,
                wellnessValue: wellnessValue,
                stressValue: stressValue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// On tablet width, the trend chart and the breakdown cards sit side by
  /// side instead of stacked. Below that, this is exactly the original
  /// single Column.
  Widget _buildData(
    BuildContext context, {
    required bool trendIsDemo,
    required String wellnessValue,
    required String stressValue,
  }) {
    final periodSelector = Center(
      child: PeriodSelector(
        selected: _period,
        onChanged: (p) => setState(() => _period = p),
      ),
    );

    if (context.isTablet) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          periodSelector,
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _chartBlock(trendIsDemo: trendIsDemo)),
              const SizedBox(width: 20),
              Expanded(
                child: _breakdownBlock(
                  trendIsDemo: trendIsDemo,
                  wellnessValue: wellnessValue,
                  stressValue: stressValue,
                ),
              ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        periodSelector,
        const SizedBox(height: 22),
        _chartBlock(trendIsDemo: trendIsDemo),
        const SizedBox(height: 26),
        _breakdownBlock(
          trendIsDemo: trendIsDemo,
          wellnessValue: wellnessValue,
          stressValue: stressValue,
        ),
      ],
    );
  }

  Widget _chartBlock({required bool trendIsDemo}) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                child: Text(
                  'Wellness Trend',
                  style: AppTypography.title,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (trendIsDemo) ...[
                const SizedBox(width: 8),
                const DemoBadge(),
              ],
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: TrendChart(
              key: ValueKey(_period),
              points: _wellnessPoints(_period),
            ),
          ),
        ],
      ),
    );
  }

  Widget _breakdownBlock({
    required bool trendIsDemo,
    required String wellnessValue,
    required String stressValue,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'Breakdown'),
        const SizedBox(height: 12),
        MetricSummaryCard(
          emoji: '🧠',
          label: 'Wellness',
          value: wellnessValue,
          positive: true,
          color: AppColors.teal,
          points: _wellnessPoints(_period),
          isDemo: trendIsDemo,
        ),
        const SizedBox(height: 12),
        MetricSummaryCard(
          emoji: '🧘',
          label: 'Stress',
          value: stressValue,
          positive: true,
          color: AppColors.warning,
          points: _stressPoints(_period),
          isDemo: trendIsDemo,
        ),
        const SizedBox(height: 12),
        MetricSummaryCard(
          emoji: '🌙',
          label: 'Sleep',
          value: '7.2h',
          positive: true,
          color: AppColors.slate,
          points: AnalyticsMock.sleep(_period),
          isDemo: true,
        ),
      ],
    );
  }
}
