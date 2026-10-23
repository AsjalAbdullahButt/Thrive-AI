import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/auth/auth_session.dart';
import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/demo_badge.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../../shared/widgets/skeleton_loader.dart';
import '../../../analytics/presentation/widgets/period_selector.dart';
import '../../../vitals/data/vitals_mock.dart';
import '../../data/dashboard_mock.dart';
// LIVE: replaced dashboard_mock as the data source with DashboardRepository.
import '../../data/dashboard_repository.dart';
import '../../models/ai_insight.dart';
import '../../models/mood_point.dart';
import '../widgets/ai_insight_card.dart';
import '../widgets/mood_bar_chart.dart';
import '../widgets/quick_log_sheet.dart';
import '../widgets/vital_card.dart';
import '../widgets/wellness_score_header.dart';

/// Dashboard tab root — wellness score, vitals, AI insight and mood trend.
/// Loads live data from [DashboardRepository] with loading / empty / error
/// states and pull-to-refresh, while keeping the existing visual design.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.mood, this.load});

  final MoodOption mood;

  /// Injectable loader (defaults to the live repository); overridden in tests.
  final Future<DashboardData> Function()? load;

  @override
  Widget build(BuildContext context) {
    final loader = load ?? DashboardRepository.instance.fetch;
    return Scaffold(
      body: AsyncLoader<DashboardData>(
        load: loader,
        loadingBuilder: (context) => const _DashboardSkeleton(),
        builder: (context, data) => _DashboardContent(mood: mood, data: data),
      ),
    );
  }
}

class _DashboardContent extends StatefulWidget {
  const _DashboardContent({required this.mood, required this.data});

  final MoodOption mood;
  final DashboardData data;

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  ChartPeriod _moodPeriod = ChartPeriod.week;

  String get _firstName {
    final full = AuthSession.instance.user?.name.trim();
    if (full == null || full.isEmpty) return 'there';
    return full.split(RegExp(r'\s+')).first;
  }

  /// Inject live HR/HRV values when present (isDemo:false marks them live).
  /// Sleep has no backend source, so it stays a demo card (isDemo defaults true).
  List<VitalSign> _vitals(LatestVitals v) => [
    v.hrValue != null
        ? VitalsMock.heartRate.copyWith(value: v.hrValue!, isDemo: false)
        : VitalsMock.heartRate,
    VitalsMock.sleep,
    v.hrvRmssd != null
        ? VitalsMock.hrv.copyWith(value: v.hrvRmssd!, isDemo: false)
        : VitalsMock.hrv,
  ];

  /// Real 7-day mood trend derived from the backend's per-day average stress.
  /// mood = calmness = 1 - avg_stress. Days without readings render as gaps.
  List<MoodPoint> _weeklyMood(List<DailyStress> series) {
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return series.map((d) {
      final label = wd[(d.day.weekday - 1) % 7];
      final s = d.avgStress;
      if (s == null) return MoodPoint(label: label, value: 0, emoji: '·');
      final calm = (1 - s).clamp(0.0, 1.0);
      final emoji = calm >= 0.66
          ? '😄'
          : calm >= 0.34
          ? '🙂'
          : '😟';
      return MoodPoint(label: label, value: calm.toDouble(), emoji: emoji);
    }).toList();
  }

  /// Insight styling derived from the REAL latest stress category; the message
  /// itself is always the backend-computed string. No mock content.
  AiInsight _insight(DashboardData data) {
    final message = data.insight;
    return switch (data.latestVitals.stressCategory) {
      'High' => AiInsight(
        emoji: '😰',
        title: 'Elevated stress',
        message: message,
        level: InsightLevel.alert,
        recommendationId: 'rec-stress',
      ),
      'Low' => AiInsight(
        emoji: '😌',
        title: 'Calm & balanced',
        message: message,
        level: InsightLevel.calm,
        recommendationId: 'rec-movement',
      ),
      _ => AiInsight(
        emoji: '🙂',
        title: 'Your stress trend',
        message: message,
        level: InsightLevel.watch,
        recommendationId: 'rec-stress',
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // With no live readings yet, the whole dashboard shows sample content
    // (every card carries a Demo badge) instead of an empty screen.
    final isDemo = !data.hasData;
    final vitals = isDemo
        ? const [VitalsMock.heartRate, VitalsMock.sleep, VitalsMock.hrv]
        : _vitals(data.latestVitals);
    // Week = real backend trend; Month has no backend source (demo content).
    final isMoodDemo = isDemo || _moodPeriod != ChartPeriod.week;
    final moodPoints = isDemo
        ? (_moodPeriod == ChartPeriod.week
              ? DashboardMock.weeklyMood
              : DashboardMock.monthlyMood)
        : _moodPeriod == ChartPeriod.week
        ? _weeklyMood(data.weeklySeries)
        : DashboardMock.monthlyMood;

    final insight = isDemo ? DashboardMock.insight : _insight(data);

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          WellnessScoreHeader(
            name: _firstName,
            score: isDemo
                ? DashboardMock.wellnessScore
                : (data.wellnessScore ?? 0),
            isDemo: isDemo,
            moodEmoji: widget.mood.emoji,
            moodLabel: widget.mood.label,
            onBellTap: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
            child: ResponsiveContent(
              // Wider cap on tablet so the two-column layout below has room
              // to actually use the extra width instead of being squeezed
              // into the phone-oriented default.
              maxWidth: context.isTablet ? 900 : Breakpoints.contentMaxWidth,
              child: _LiveBody(
                vitals: vitals,
                insight: insight,
                insightIsDemo: isDemo,
                moodPeriod: _moodPeriod,
                moodPoints: moodPoints,
                moodIsDemo: isMoodDemo,
                onPeriodChanged: (p) => setState(() => _moodPeriod = p),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown while [DashboardData] loads: the wellness-ring header and the
/// three-up vitals row, shaped like the real content instead of a spinner.
class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          const GradientHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLoader.onDark(width: 110, height: 13),
                          SizedBox(height: 8),
                          SkeletonLoader.onDark(width: 140, height: 20),
                        ],
                      ),
                    ),
                    SkeletonLoader.circle(
                      size: 42,
                      baseColor: Color.fromRGBO(255, 255, 255, 0.16),
                      highlightColor: Color.fromRGBO(255, 255, 255, 0.32),
                    ),
                  ],
                ),
                SizedBox(height: 26),
                Row(
                  children: [
                    SkeletonLoader.circle(
                      size: 88,
                      baseColor: Color.fromRGBO(255, 255, 255, 0.16),
                      highlightColor: Color.fromRGBO(255, 255, 255, 0.32),
                    ),
                    SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SkeletonLoader.onDark(width: 100, height: 12),
                          SizedBox(height: 8),
                          SkeletonLoader.onDark(width: 160, height: 14),
                          SizedBox(height: 12),
                          SkeletonLoader.onDark(width: 90, height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
            child: ResponsiveContent(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SkeletonLoader(width: 100, height: 14),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < 3; i++) ...[
                        Expanded(child: _vitalCardSkeleton()),
                        if (i < 2) const SizedBox(width: 12),
                      ],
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

  Widget _vitalCardSkeleton() {
    return const AppCard(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonLoader.circle(size: 22),
          SizedBox(height: 12),
          SkeletonLoader(width: 40, height: 20),
          SizedBox(height: 6),
          SkeletonLoader(width: 60, height: 10),
        ],
      ),
    );
  }
}

class _LiveBody extends StatelessWidget {
  const _LiveBody({
    required this.vitals,
    required this.insight,
    required this.insightIsDemo,
    required this.moodPeriod,
    required this.moodPoints,
    required this.moodIsDemo,
    required this.onPeriodChanged,
  });

  final List<VitalSign> vitals;
  final AiInsight insight;
  final bool insightIsDemo;
  final ChartPeriod moodPeriod;
  final List<MoodPoint> moodPoints;
  final bool moodIsDemo;
  final ValueChanged<ChartPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    // On tablet width, the vitals+insight block and the mood trend card sit
    // side by side instead of stacked — two independent content blocks that
    // otherwise leave the extra width unused. Below that, this is exactly
    // the original single Column.
    if (context.isTablet) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _vitalsAndInsight(context)),
          const SizedBox(width: 20),
          Expanded(child: _moodTrendCard(context)),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _vitalsAndInsight(context),
        const SizedBox(height: 24),
        _moodTrendCard(context),
      ],
    );
  }

  Widget _vitalsAndInsight(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'Vital Signs'),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < vitals.length; i++) ...[
              Expanded(
                child: Stack(
                  children: [
                    VitalCard(
                      vital: vitals[i],
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.vitalDetail,
                        arguments: vitals[i].type,
                      ),
                    ),
                    if (vitals[i].isDemo)
                      const Positioned(
                        top: 8,
                        right: 8,
                        child: DemoBadge(),
                      ),
                  ],
                ),
              ),
              if (i < vitals.length - 1) const SizedBox(width: 12),
            ],
          ],
        ),
        const SizedBox(height: 24),
        if (insightIsDemo) ...[
          const Align(alignment: Alignment.centerRight, child: DemoBadge()),
          const SizedBox(height: 8),
        ],
        AiInsightCard(
          insight: insight,
          onView: () => Navigator.pushNamed(
            context,
            AppRoutes.recommendationDetail,
            arguments: insight.recommendationId,
          ),
        ),
      ],
    );
  }

  Widget _moodTrendCard(BuildContext context) {
    return AppCard(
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
                      child: Text('Mood Trend', style: AppTypography.title),
                    ),
                    if (moodIsDemo) ...[
                      const SizedBox(width: 8),
                      const DemoBadge(),
                    ],
                  ],
                ),
              ),
              PeriodSelector(
                selected: moodPeriod,
                periods: const [ChartPeriod.week, ChartPeriod.month],
                onChanged: onPeriodChanged,
              ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: MoodBarChart(key: ValueKey(moodPeriod), points: moodPoints),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 12),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pushNamed(context, AppRoutes.analytics),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'View detailed analytics',
                    style: AppTypography.cardTitle.copyWith(
                      color: AppColors.teal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  LucideIcons.arrowRight,
                  color: AppColors.teal,
                  size: 18,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
