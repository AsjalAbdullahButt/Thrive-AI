import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/auth/auth_session.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/async_loader.dart';
import '../../../../shared/widgets/empty_state.dart';
import '../../../../shared/widgets/section_title.dart';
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
    if (full == null || full.isEmpty) return DashboardMock.firstName;
    return full.split(RegExp(r'\s+')).first;
  }

  /// Keep the mock cards' visuals; inject live HR/HRV values when present.
  /// Sleep has no backend source, so it stays as the mock card.
  List<VitalSign> _vitals(LatestVitals v) => [
    v.hrValue != null
        ? VitalsMock.heartRate.copyWith(value: v.hrValue!)
        : VitalsMock.heartRate,
    VitalsMock.sleep,
    v.hrvRmssd != null
        ? VitalsMock.hrv.copyWith(value: v.hrvRmssd!)
        : VitalsMock.hrv,
  ];

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final vitals = _vitals(data.latestVitals);
    final moodPoints = _moodPeriod == ChartPeriod.week
        ? DashboardMock.weeklyMood
        : DashboardMock.monthlyMood;

    // Live insight text on the existing card; mock styling preserved.
    final insight = AiInsight(
      emoji: DashboardMock.insight.emoji,
      title: DashboardMock.insight.title,
      message: data.insight.isNotEmpty
          ? data.insight
          : DashboardMock.insight.message,
      level: DashboardMock.insight.level,
      recommendationId: DashboardMock.insight.recommendationId,
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        children: [
          WellnessScoreHeader(
            name: _firstName,
            score: data.wellnessScore ?? 0,
            moodEmoji: widget.mood.emoji,
            moodLabel: widget.mood.label,
            onBellTap: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
            child: ResponsiveContent(
              child: data.hasData
                  ? _LiveBody(
                      vitals: vitals,
                      insight: insight,
                      moodPeriod: _moodPeriod,
                      moodPoints: moodPoints,
                      onPeriodChanged: (p) => setState(() => _moodPeriod = p),
                    )
                  : const _DashboardEmpty(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty state mirroring the backend's `has_data:false` payload.
class _DashboardEmpty extends StatelessWidget {
  const _DashboardEmpty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 32),
      child: EmptyState(
        icon: LucideIcons.activity,
        title: 'No readings yet',
        message:
            'Start a session and connect your device to see your wellness '
            'score, vitals and trends here.',
      ),
    );
  }
}

class _LiveBody extends StatelessWidget {
  const _LiveBody({
    required this.vitals,
    required this.insight,
    required this.moodPeriod,
    required this.moodPoints,
    required this.onPeriodChanged,
  });

  final List<VitalSign> vitals;
  final AiInsight insight;
  final ChartPeriod moodPeriod;
  final List<MoodPoint> moodPoints;
  final ValueChanged<ChartPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(title: 'Vital Signs'),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < vitals.length; i++) ...[
              Expanded(
                child: VitalCard(
                  vital: vitals[i],
                  onTap: () => Navigator.pushNamed(
                    context,
                    AppRoutes.vitalDetail,
                    arguments: vitals[i].type,
                  ),
                ),
              ),
              if (i < vitals.length - 1) const SizedBox(width: 12),
            ],
          ],
        ),
        const SizedBox(height: 24),
        AiInsightCard(
          insight: insight,
          onView: () => Navigator.pushNamed(
            context,
            AppRoutes.recommendationDetail,
            arguments: insight.recommendationId,
          ),
        ),
        const SizedBox(height: 24),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text('Mood Trend', style: AppTypography.title),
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
                child: MoodBarChart(
                  key: ValueKey(moodPeriod),
                  points: moodPoints,
                ),
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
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
        ),
      ],
    );
  }
}
