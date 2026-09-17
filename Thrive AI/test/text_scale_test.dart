// Phase 4 accessibility check: renders the dashboard at larger text-scale
// factors (1.3x, 2.0x) and asserts no layout overflow, so users who bump up
// their system font size don't see clipped/overflowing content.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/features/dashboard/data/dashboard_repository.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/widgets/quick_log_sheet.dart'
    show moodOptions;

Future<void> _checkTextScale(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final errors = <FlutterErrorDetails>[];
  final previousOnError = FlutterError.onError;
  FlutterError.onError = errors.add;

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

  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: DashboardScreen(
        mood: moodOptions[2],
        load: () async => sampleDashboard,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();

  FlutterError.onError = previousOnError;

  if (errors.isNotEmpty) {
    for (final e in errors) {
      debugPrint('### text scale ${scale}x ###\n$e');
    }
    fail('Dashboard at ${scale}x text scale produced ${errors.length} '
        'layout error(s)');
  }
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets('Dashboard has no overflow at 1.3x text scale', (tester) async {
    await _checkTextScale(tester, 1.3);
  });

  testWidgets('Dashboard has no overflow at 2.0x text scale', (tester) async {
    await _checkTextScale(tester, 2.0);
  });
}
