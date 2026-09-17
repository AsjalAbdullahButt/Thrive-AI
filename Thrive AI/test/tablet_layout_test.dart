// Phase 5: verifies the dashboard and analytics screens switch to a
// two-column layout at tablet width (>= Breakpoints.tablet) and stay in the
// original single-column layout below it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/responsive/breakpoints.dart';
import 'package:thrive_ai/features/analytics/data/analytics_repository.dart';
import 'package:thrive_ai/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:thrive_ai/features/dashboard/data/dashboard_repository.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/widgets/quick_log_sheet.dart'
    show moodOptions;

Future<void> _setWidth(WidgetTester tester, double width) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// True if [a] and [b] share a common ancestor [Row] — the marker of the
/// tablet two-column layout, since neither block is a Row's descendant in
/// the original (and below-tablet) single-Column arrangement.
bool _shareARow(Finder a, Finder b) {
  final rows = find.ancestor(of: a, matching: find.byType(Row)).evaluate();
  for (final row in rows) {
    final rowFinder = find.byWidget(row.widget);
    if (find.descendant(of: rowFinder, matching: b).evaluate().isNotEmpty) {
      return true;
    }
  }
  return false;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final sampleVitals = LatestVitals(
    hrValue: 72,
    hrvRmssd: 42,
    estimatedStress: 0.3,
    stressCategory: 'low',
    measuredAt: DateTime(2024, 1, 7),
  );
  final sampleWeek = [
    for (var i = 0; i < 7; i++)
      DailyStress(
        day: DateTime(2024, 1, i + 1),
        avgStress: 0.3 + i * 0.02,
        readingCount: 3,
      ),
  ];
  final sampleDashboard = DashboardData(
    hasData: true,
    wellnessScore: 78,
    moodTag: 'calm',
    insight: 'Your stress is trending down — keep it up.',
    latestVitals: sampleVitals,
    weeklySeries: sampleWeek,
  );

  testWidgets('Dashboard stacks vitals and mood trend below tablet width', (
    tester,
  ) async {
    await _setWidth(tester, Breakpoints.tablet - 1);
    await tester.pumpWidget(
      MaterialApp(
        home: DashboardScreen(
          mood: moodOptions[2],
          load: () async => sampleDashboard,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // SectionTitle renders its label in all-caps.
    expect(find.text('VITAL SIGNS'), findsOneWidget);
    expect(find.text('Mood Trend'), findsOneWidget);
    expect(
      _shareARow(find.text('VITAL SIGNS'), find.text('Mood Trend')),
      isFalse,
      reason: 'below tablet width the two blocks must not share a Row',
    );
  });

  testWidgets(
    'Dashboard shows vitals and mood trend side by side at tablet width',
    (tester) async {
      await _setWidth(tester, Breakpoints.tablet + 200);
      await tester.pumpWidget(
        MaterialApp(
          home: DashboardScreen(
            mood: moodOptions[2],
            load: () async => sampleDashboard,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('VITAL SIGNS'), findsOneWidget);
      expect(find.text('Mood Trend'), findsOneWidget);
      expect(
        _shareARow(find.text('VITAL SIGNS'), find.text('Mood Trend')),
        isTrue,
        reason: 'at tablet width the two blocks should share a common Row',
      );
    },
  );

  testWidgets(
    'Analytics shows chart and breakdown side by side at tablet width',
    (tester) async {
      await _setWidth(tester, Breakpoints.tablet + 200);
      await tester.pumpWidget(
        MaterialApp(
          home: AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: [
                DailyStress(
                  day: DateTime(2024, 1, 1),
                  avgStress: 0.4,
                  readingCount: 2,
                ),
              ],
              sessions: const [],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Wellness Trend'), findsOneWidget);
      expect(find.text('BREAKDOWN'), findsOneWidget);
      expect(
        _shareARow(find.text('Wellness Trend'), find.text('BREAKDOWN')),
        isTrue,
        reason: 'at tablet width chart and breakdown should share a common '
            'Row',
      );
    },
  );

  testWidgets(
    'Analytics stacks chart and breakdown below tablet width',
    (tester) async {
      await _setWidth(tester, Breakpoints.tablet - 1);
      await tester.pumpWidget(
        MaterialApp(
          home: AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: [
                DailyStress(
                  day: DateTime(2024, 1, 1),
                  avgStress: 0.4,
                  readingCount: 2,
                ),
              ],
              sessions: const [],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Wellness Trend'), findsOneWidget);
      expect(find.text('BREAKDOWN'), findsOneWidget);
      expect(
        _shareARow(find.text('Wellness Trend'), find.text('BREAKDOWN')),
        isFalse,
        reason: 'below tablet width the two blocks must not share a Row',
      );
    },
  );
}
