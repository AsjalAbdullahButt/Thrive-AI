// Renders every screen at a small phone size (360x640) and asserts there are
// no layout errors (e.g. RenderFlex overflow). Guards against regressions in
// the responsiveness pass.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:frontend/core/routing/app_router.dart';
import 'package:frontend/shared/models/vital_sign.dart';

import 'package:frontend/features/analytics/presentation/screens/analytics_screen.dart';
import 'package:frontend/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:frontend/features/auth/presentation/screens/login_screen.dart';
import 'package:frontend/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:frontend/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:frontend/features/auth/presentation/screens/signup_flow_screen.dart';
import 'package:frontend/features/auth/presentation/screens/splash_screen.dart';
import 'package:frontend/features/chat/presentation/screens/chat_screen.dart';
import 'package:frontend/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:frontend/features/dashboard/presentation/screens/notifications_screen.dart';
import 'package:frontend/features/dashboard/presentation/widgets/quick_log_sheet.dart';
import 'package:frontend/features/medical_history/data/medical_history_mock.dart';
import 'package:frontend/features/medical_history/presentation/screens/medical_event_detail_screen.dart';
import 'package:frontend/features/medical_history/presentation/screens/medical_history_screen.dart';
import 'package:frontend/features/onboarding/presentation/screens/connect_device_screen.dart';
import 'package:frontend/features/onboarding/presentation/screens/home_screen.dart';
import 'package:frontend/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:frontend/features/profile/presentation/screens/personal_details_screen.dart';
import 'package:frontend/features/profile/presentation/screens/profile_screen.dart';
import 'package:frontend/features/profile/presentation/screens/settings_screen.dart';
import 'package:frontend/features/profile/presentation/screens/wearable_device_screen.dart';
import 'package:frontend/features/recommendations/presentation/screens/breathing_session_screen.dart';
import 'package:frontend/features/recommendations/presentation/screens/recommendation_detail_screen.dart';
import 'package:frontend/features/shell/presentation/screens/main_shell.dart';
import 'package:frontend/features/vitals/presentation/screens/vital_detail_screen.dart';
import 'package:frontend/features/vitals/presentation/screens/vitals_screen.dart';

void main() {
  // Fonts are not fetched in tests; the fallback metrics are wider than Sora,
  // so passing here gives headroom over the real on-device layout.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final screens = <String, Widget>{
    'Splash': const SplashScreen(),
    'Home': const HomeScreen(),
    'Login': const LoginScreen(),
    'Signup': const SignupFlowScreen(),
    'Forgot': const ForgotPasswordScreen(),
    'OTP': const OtpVerificationScreen(),
    'Reset': const ResetPasswordScreen(),
    'Connect': const ConnectDeviceScreen(),
    'MainShell': const MainShell(),
    'Dashboard': DashboardScreen(mood: moodOptions[2]),
    'Vitals': const VitalsScreen(),
    'Chat': const ChatScreen(moodEmoji: '😌', moodLabel: 'Calm'),
    'Profile': const ProfileScreen(),
    'Notifications': const NotificationsScreen(),
    'VitalDetail-HR': const VitalDetailScreen(type: VitalType.heartRate),
    'VitalDetail-Sleep': const VitalDetailScreen(type: VitalType.sleep),
    'VitalDetail-HRV': const VitalDetailScreen(type: VitalType.hrv),
    'Recommendation': const RecommendationDetailScreen(id: 'rec-stress'),
    'Breathing': const BreathingSessionScreen(),
    'Analytics': const AnalyticsScreen(),
    'PersonalDetails': const PersonalDetailsScreen(),
    'EditProfile': const EditProfileScreen(),
    'Settings': const SettingsScreen(),
    'Wearable': const WearableDeviceScreen(),
    'MedicalHistory': const MedicalHistoryScreen(),
    'MedicalEventDetail': MedicalEventDetailScreen(
      event: MedicalHistoryMock.all.first,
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
