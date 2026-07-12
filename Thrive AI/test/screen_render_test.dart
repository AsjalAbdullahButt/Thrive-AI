// Renders every screen at a small phone size (360x640) and asserts there are
// no layout errors (e.g. RenderFlex overflow). Guards against regressions in
// the responsiveness pass.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/routing/app_router.dart';
import 'package:thrive_ai/shared/models/vital_sign.dart';

// Live-data models — injected as fake loaders so screens render their data
// state in tests without performing any real network call.
import 'package:thrive_ai/features/dashboard/data/dashboard_repository.dart';
import 'package:thrive_ai/features/analytics/data/analytics_repository.dart'
    show AnalyticsData;
import 'package:thrive_ai/features/profile/data/profile_repository.dart';

import 'package:thrive_ai/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/login_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/privacy_policy_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/signup_flow_screen.dart';
import 'package:thrive_ai/features/auth/presentation/screens/splash_screen.dart';
import 'package:thrive_ai/features/chat/presentation/screens/chat_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/screens/notifications_screen.dart';
import 'package:thrive_ai/features/dashboard/presentation/widgets/quick_log_sheet.dart';
import 'package:thrive_ai/features/medical_history/models/medical_event.dart';
import 'package:thrive_ai/features/medical_history/presentation/screens/medical_event_detail_screen.dart';
import 'package:thrive_ai/features/medical_history/presentation/screens/medical_history_screen.dart';
import 'package:thrive_ai/features/onboarding/presentation/screens/connect_device_screen.dart';
import 'package:thrive_ai/features/onboarding/presentation/screens/home_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/personal_details_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/profile_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/settings_screen.dart';
import 'package:thrive_ai/features/profile/presentation/screens/wearable_device_screen.dart';
import 'package:thrive_ai/features/recommendations/presentation/screens/breathing_session_screen.dart';
import 'package:thrive_ai/features/recommendations/presentation/screens/recommendation_detail_screen.dart';
import 'package:thrive_ai/features/shell/presentation/screens/main_shell.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vital_detail_screen.dart';
import 'package:thrive_ai/features/vitals/presentation/screens/vitals_screen.dart';

void main() {
  // Fonts are not fetched in tests; the fallback metrics are wider than Sora,
  // so passing here gives headroom over the real on-device layout.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  // Fake live payloads injected via each screen's `load` so the data state
  // renders without any network call (no pending timers in tests).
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
  const sampleAnalytics = AnalyticsData(weeklySeries: [], sessions: []);
  final sampleProfile = ProfileData(
    userId: 'u-1',
    name: 'Sarah Chen',
    email: 'sarah.chen@email.com',
    gender: 'Female',
    dateOfBirth: DateTime(1995, 5, 5),
  );

  final screens = <String, Widget>{
    'Splash': const SplashScreen(),
    'Home': const HomeScreen(),
    'Login': const LoginScreen(),
    'Signup': const SignupFlowScreen(),
    'Forgot': const ForgotPasswordScreen(),
    'OTP': const OtpVerificationScreen(),
    'Reset': const ResetPasswordScreen(),
    'Connect': const ConnectDeviceScreen(),
    'PrivacyPolicy': const PrivacyPolicyScreen(),
    'MainShell': const MainShell(),
    'Dashboard': DashboardScreen(
      mood: moodOptions[2],
      load: () async => sampleDashboard,
    ),
    'Vitals': VitalsScreen(load: () async => sampleVitals),
    'Chat': const ChatScreen(moodEmoji: '😌', moodLabel: 'Calm'),
    'Profile': ProfileScreen(load: () async => sampleProfile),
    'Notifications': NotificationsScreen(load: () async => const []),
    'VitalDetail-HR': VitalDetailScreen(
      type: VitalType.heartRate,
      load: () async => sampleVitals,
    ),
    'VitalDetail-Sleep': VitalDetailScreen(
      type: VitalType.sleep,
      load: () async => sampleVitals,
    ),
    'VitalDetail-HRV': VitalDetailScreen(
      type: VitalType.hrv,
      load: () async => sampleVitals,
    ),
    'Recommendation': const RecommendationDetailScreen(id: 'rec-stress'),
    'Breathing': const BreathingSessionScreen(),
    'Analytics': AnalyticsScreen(load: () async => sampleAnalytics),
    'PersonalDetails': PersonalDetailsScreen(load: () async => sampleProfile),
    'EditProfile': const EditProfileScreen(),
    'Settings': const SettingsScreen(),
    'Wearable': const WearableDeviceScreen(),
    'MedicalHistory': const MedicalHistoryScreen(),
    'MedicalEventDetail': MedicalEventDetailScreen(
      event: MedicalEvent(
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
      ),
    ),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key} renders at 360x640 without layout errors', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final errors = <FlutterErrorDetails>[];
      final previousOnError = FlutterError.onError;
      FlutterError.onError = errors.add;

      await tester.pumpWidget(
        MaterialApp(
          home: entry.value,
          onGenerateRoute: AppRouter.onGenerateRoute,
        ),
      );
      // Not pumpAndSettle: several screens loop animations indefinitely.
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 500));

      FlutterError.onError = previousOnError;

      if (errors.isNotEmpty) {
        for (final error in errors) {
          debugPrint('### ${entry.key} ###\n$error');
        }
        fail('${entry.key} produced ${errors.length} layout error(s)');
      }
    });
  }
}
