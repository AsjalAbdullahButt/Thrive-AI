// Verifies the Phase-8 loading / empty / error / data flow for the converted
// live screens, driving each via an injected fake `load` (no real network).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/network/api_exception.dart';
import 'package:thrive_ai/features/analytics/data/analytics_repository.dart';
import 'package:thrive_ai/features/analytics/models/trend_point.dart';
import 'package:thrive_ai/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:thrive_ai/features/dashboard/data/dashboard_repository.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/widgets/quick_log_sheet.dart';
import 'package:thrive_ai/features/profile/data/profile_repository.dart';
import 'package:thrive_ai/features/profile/presentation/screens/personal_details_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/profile_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/wearable_device_screen.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vital_detail_screen.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vitals_screen.dart';
import 'package:thrive_ai/shared/models/vital_sign.dart';
import 'package:thrive_ai/shared/widgets/demo_badge.dart';
import 'package:thrive_ai/shared/widgets/skeleton_loader.dart';

DashboardData _dashboard({required bool hasData}) => DashboardData(
  hasData: hasData,
  wellnessScore: hasData ? 78 : null,
  moodTag: hasData ? 'calm' : null,
  insight: hasData ? 'Trending down — nice work.' : 'No data yet.',
  latestVitals: hasData
      ? LatestVitals(hrValue: 72, hrvRmssd: 42, measuredAt: DateTime(2024))
      : const LatestVitals(),
  weeklySeries: const [],
);

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Dashboard shows a content-shaped skeleton while loading', (
    tester,
  ) async {
    final never = Completer<DashboardData>(); // never completes
    await tester.pumpWidget(
      _wrap(DashboardScreen(mood: moodOptions[2], load: () => never.future)),
    );
    await tester.pump(); // first frame: still waiting
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(SkeletonLoader), findsWidgets);
  });

  testWidgets('Dashboard renders the data state', (tester) async {
    await tester.pumpWidget(
      _wrap(
        DashboardScreen(
          mood: moodOptions[2],
          load: () async => _dashboard(hasData: true),
        ),
      ),
    );
    await tester.pump(); // resolve the future
    await tester.pump();
    // SectionTitle renders its label in all-caps.
    expect(find.text('VITAL SIGNS'), findsOneWidget);
    expect(find.text('No readings yet'), findsNothing);
  });

  testWidgets('Dashboard shows Demo-badged sample data on has_data:false', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        DashboardScreen(
          mood: moodOptions[2],
          load: () async => _dashboard(hasData: false),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('No readings yet'), findsNothing);
    expect(find.text('VITAL SIGNS'), findsOneWidget);
    // Header score + three vital cards + AI insight + mood trend.
    expect(find.byType(DemoBadge), findsNWidgets(6));
  });

  testWidgets('Dashboard renders error + Retry when the load fails', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        DashboardScreen(
          mood: moodOptions[2],
          load: () async => throw const ApiException('Cannot reach server'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Cannot reach server'), findsOneWidget);
  });

  testWidgets('Vitals shows Demo-badged sample tiles when there is no reading', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(VitalsScreen(load: () async => const LatestVitals())),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('No readings yet'), findsNothing);
    expect(find.text('Heart Rate'), findsOneWidget);
    expect(find.byType(DemoBadge), findsNWidgets(3));
  });

  testWidgets('Vitals badges the sourceless Sleep card as Demo, not the live '
      'HR/HRV cards', (tester) async {
    await tester.pumpWidget(
      _wrap(
        VitalsScreen(
          load: () async =>
              LatestVitals(hrValue: 72, hrvRmssd: 42, measuredAt: DateTime(2024)),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // Exactly one Demo badge: Sleep (no backend source). HR + HRV are live.
    expect(find.byType(DemoBadge), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
  });

  testWidgets('Profile renders the live user name', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ProfileScreen(
          load: () async => const ProfileData(
            userId: 'u-1',
            name: 'Ada Lovelace',
            email: 'ada@example.com',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Ada Lovelace'), findsOneWidget);
  });

  testWidgets('Profile badges the static Wellness Overview rings as Demo', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        ProfileScreen(
          load: () async => const ProfileData(
            userId: 'u-1',
            name: 'Ada Lovelace',
            email: 'ada@example.com',
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('WELLNESS OVERVIEW'), findsOneWidget);
    expect(find.byType(DemoBadge), findsOneWidget);
  });

  testWidgets(
    'PersonalDetails badges the static Wellness Overview and Wearable '
    'Device sections as Demo',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          PersonalDetailsScreen(
            load: () async => const ProfileData(
              userId: 'u-1',
              name: 'Ada Lovelace',
              email: 'ada@example.com',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // One badge next to Wellness Overview, one next to Wearable Device.
      expect(find.byType(DemoBadge), findsNWidgets(2));
    },
  );

  testWidgets('WearableDevice screen badges its static status as Demo', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(const WearableDeviceScreen()));
    await tester.pump();
    await tester.pump();
    expect(find.byType(DemoBadge), findsOneWidget);
  });

  testWidgets(
    'VitalDetail badges the Sleep hero value as Demo (no backend source)',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          VitalDetailScreen(
            type: VitalType.sleep,
            load: () async =>
                LatestVitals(hrValue: 72, hrvRmssd: 42, measuredAt: DateTime(2024)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // Hero header badge + Trend badge + Recent Readings badge.
      expect(find.byType(DemoBadge), findsNWidgets(3));
    },
  );

  testWidgets(
    'VitalDetail does not badge the Heart Rate hero value when live',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          VitalDetailScreen(
            type: VitalType.heartRate,
            load: () async =>
                LatestVitals(hrValue: 72, hrvRmssd: 42, measuredAt: DateTime(2024)),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // Trend + Recent Readings badges remain (series/history are still
      // sample data); the hero header is live so it carries no badge.
      expect(find.byType(DemoBadge), findsNWidgets(2));
    },
  );

  testWidgets(
    'Analytics badges the Trend chart + Wellness/Stress cards as Demo when '
    'there is no live data at all (Sleep always carries its own badge too)',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: const [],
              sessions: [
                SessionData(sessionId: 's1', userId: 'u1', startTime: DateTime(2024, 1, 1)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // Trend title + Wellness card + Stress card + Sleep card.
      expect(find.byType(DemoBadge), findsNWidgets(4));
      // The demo-badged cards show sample numbers, not dashes.
      expect(find.text('—'), findsNothing);
    },
  );

  testWidgets(
    'Analytics does not badge the Trend chart or Wellness/Stress cards on '
    'the week period when there are real stress readings',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: [
                DailyStress(day: DateTime(2024, 1, 1), avgStress: 0.4, readingCount: 2),
              ],
              sessions: const [],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      // Sleep is the only card with no backend source — one badge remains.
      expect(find.byType(DemoBadge), findsOneWidget);
      expect(find.text('Sleep'), findsOneWidget);
    },
  );

  testWidgets(
    'Analytics does not badge the 1M period when there is enough session '
    'history for a real weekly-bucketed series',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: const [],
              sessions: [
                SessionData(sessionId: 's1', userId: 'u1', startTime: DateTime(2024, 1, 1)),
              ],
              monthlyStressSeries: const [TrendPoint(label: 'W1', value: 40)],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('1M'));
      await tester.pumpAndSettle();
      // Sleep is still mock; Wellness/Stress/Trend are real for this period.
      expect(find.byType(DemoBadge), findsOneWidget);
    },
  );

  testWidgets(
    'Analytics keeps the Demo badge on the 1M period when there is not '
    'enough session history to fill a single weekly bucket',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          AnalyticsScreen(
            load: () async => AnalyticsData(
              weeklySeries: const [],
              sessions: [
                SessionData(sessionId: 's1', userId: 'u1', startTime: DateTime(2024, 1, 1)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('1M'));
      await tester.pumpAndSettle();
      expect(find.byType(DemoBadge), findsNWidgets(4));
    },
  );
}
