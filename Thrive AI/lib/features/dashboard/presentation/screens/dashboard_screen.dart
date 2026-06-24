import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../../analytics/presentation/widgets/period_selector.dart';
import '../../../vitals/data/vitals_mock.dart';
import '../../data/dashboard_mock.dart';
import '../widgets/ai_insight_card.dart';
import '../widgets/mood_bar_chart.dart';
import '../widgets/quick_log_sheet.dart';
import '../widgets/vital_card.dart';
import '../widgets/wellness_score_header.dart';

/// Dashboard tab root — wellness score, vitals, AI insight and mood trend.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.mood});

  final MoodOption mood;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  ChartPeriod _moodPeriod = ChartPeriod.week;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final vitals = VitalsMock.all;
    final moodPoints = _moodPeriod == ChartPeriod.week
        ? DashboardMock.weeklyMood
        : DashboardMock.monthlyMood;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            WellnessScoreHeader(
              name: DashboardMock.firstName,
              score: DashboardMock.wellnessScore,
              moodEmoji: widget.mood.emoji,
              moodLabel: widget.mood.label,
              onBellTap: () =>
                  Navigator.pushNamed(context, AppRoutes.notifications),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 22, 20, bottomInset + 24),
              child: ResponsiveContent(
                child: Column(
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
                      insight: DashboardMock.insight,
                      onView: () => Navigator.pushNamed(
                        context,
                        AppRoutes.recommendationDetail,
                        arguments: DashboardMock.insight.recommendationId,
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
                                child: Text(
                                  'Mood Trend',
                                  style: AppTypography.title,
                                ),
                              ),
                              PeriodSelector(
                                selected: _moodPeriod,
                                periods: const [
                                  ChartPeriod.week,
                                  ChartPeriod.month,
                                ],
                                onChanged: (p) =>
                                    setState(() => _moodPeriod = p),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            child: MoodBarChart(
                              key: ValueKey(_moodPeriod),
                              points: moodPoints,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Divider(height: 1, color: AppColors.border),
                          const SizedBox(height: 12),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.analytics,
                            ),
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
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
