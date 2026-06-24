import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/models/vital_sign.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/gradient_header.dart';
import '../../../../shared/widgets/section_title.dart';
import '../../data/analytics_mock.dart';
import '../widgets/metric_summary_card.dart';
import '../widgets/period_selector.dart';
import '../widgets/trend_chart.dart';

/// Trends screen — period-switchable wellness chart with metric summaries.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  ChartPeriod _period = ChartPeriod.week;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            GradientHeader(
              child: Row(
                children: [
                  GradientHeader.iconButton(
                    icon: LucideIcons.chevronLeft,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Analytics',
                      style: AppTypography.title.copyWith(
                        color: AppColors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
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
                    Center(
                      child: PeriodSelector(
                        selected: _period,
                        onChanged: (p) => setState(() => _period = p),
                      ),
                    ),
                    const SizedBox(height: 22),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Wellness Trend', style: AppTypography.title),
                          const SizedBox(height: 18),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 350),
                            child: TrendChart(
                              key: ValueKey(_period),
                              points: AnalyticsMock.wellness(_period),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 26),
                    const SectionTitle(title: 'Breakdown'),
                    const SizedBox(height: 12),
                    MetricSummaryCard(
                      emoji: '🧠',
                      label: 'Wellness',
                      value: '78',
                      delta: '+6%',
                      positive: true,
                      color: AppColors.teal,
                      points: AnalyticsMock.wellness(_period),
                    ),
                    const SizedBox(height: 12),
                    MetricSummaryCard(
                      emoji: '🧘',
                      label: 'Stress',
                      value: '42',
                      delta: '-8%',
                      positive: true,
                      color: AppColors.warning,
                      points: AnalyticsMock.stress(_period),
                    ),
                    const SizedBox(height: 12),
                    MetricSummaryCard(
                      emoji: '🌙',
                      label: 'Sleep',
                      value: '7.2h',
                      delta: '+0.4h',
                      positive: true,
                      color: AppColors.slate,
                      points: AnalyticsMock.sleep(_period),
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
