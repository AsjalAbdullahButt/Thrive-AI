// Smoke-tests the three Phase 2 Hero pairs (vitals, medical history,
// recommendations): pushes from the list screen to its detail screen through
// the real AppRouter (shared PageRouteBuilder transition + Hero) and asserts
// no FlutterError fires (e.g. "multiple heroes share the same tag") and the
// destination screen actually renders.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/routing/app_router.dart';
import 'package:thrive_ai/core/routing/app_routes.dart';
import 'package:thrive_ai/features/dashboard/data/dashboard_repository.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/widgets/quick_log_sheet.dart'
    show moodOptions;
import 'package:thrive_ai/features/medical_history/models/medical_event.dart';
import 'package:thrive_ai/features/medical_history/presentation/screens/medical_event_detail_screen.dart';
import 'package:thrive_ai/features/medical_history/presentation/widgets/timeline_item.dart';
import 'package:thrive_ai/features/recommendations/presentation/screens/recommendation_detail_screen.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vital_detail_screen.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vitals_screen.dart';

Future<List<FlutterErrorDetails>> _pushAndTap(
  WidgetTester tester,
  Widget listScreen,
  Finder tapTarget,
) async {
  final errors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = errors.add;

  await tester.pumpWidget(
    MaterialApp(home: listScreen, onGenerateRoute: AppRouter.onGenerateRoute),
  );
  await tester.pumpAndSettle(
    const Duration(milliseconds: 50),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );

  await tester.tap(tapTarget);
  // Drives the 250ms shared transition + Hero flight + the destination
  // screen's own async load to completion.
  await tester.pumpAndSettle(
    const Duration(milliseconds: 50),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );

  FlutterError.onError = previousOnError;
  return errors;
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

  testWidgets('vitals list -> vital detail Hero transition has no errors', (
    tester,
  ) async {
    final errors = await _pushAndTap(
      tester,
      VitalsScreen(load: () async => sampleVitals),
      find.text('Heart Rate'),
    );

    expect(errors, isEmpty, reason: errors.map((e) => e.summary).join('\n'));
    // The pushed VitalDetailScreen resolves its `load` via the real
    // repository (named routes can't inject test fakes), so it may land on
    // its own error state here — what this test guards is the Hero flight
    // itself, hence checking the route landed rather than its data state.
    expect(find.byType(VitalDetailScreen), findsOneWidget);
  });

  testWidgets(
    'medical timeline -> event detail Hero transition has no errors',
    (tester) async {
      // MedicalHistoryScreen reads from the on-device MedicalHistoryStore,
      // which is empty (and not network-backed) in a fresh test — so this
      // reproduces its exact TimelineItem wiring directly instead of
      // seeding that store, which is unrelated to what this test guards.
      final event = MedicalEvent(
        id: 'test-1',
        emoji: '🩺',
        title: 'Annual Physical',
        category: MedicalCategory.physical,
        date: 'Jun 1, 2026',
        dateTime: DateTime(2026, 6, 1),
        provider: 'Dr. Test',
        summary: 'Routine check-up.',
        details: 'Everything within normal range.',
        tags: const ['Routine'],
      );
      final errors = await _pushAndTap(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TimelineItem(
              event: event,
              isLast: true,
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.medicalEventDetail,
                arguments: event,
              ),
            ),
          ),
        ),
        find.byType(InkWell).first,
      );

      expect(errors, isEmpty, reason: errors.map((e) => e.summary).join('\n'));
      expect(find.byType(MedicalEventDetailScreen), findsOneWidget);
    },
  );

  testWidgets(
    'dashboard insight -> recommendation detail Hero transition has no errors',
    (tester) async {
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

      final errors = await _pushAndTap(
        tester,
        DashboardScreen(mood: moodOptions[2], load: () async => sampleDashboard),
        find.text('View Recommendation'),
      );

      expect(errors, isEmpty, reason: errors.map((e) => e.summary).join('\n'));
      expect(find.byType(RecommendationDetailScreen), findsOneWidget);
    },
  );
}
