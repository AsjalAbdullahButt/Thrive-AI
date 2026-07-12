import 'package:flutter/material.dart';

import '../../features/analytics/presentation/screens/analytics_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/otp_verification_screen.dart';
import '../../features/auth/presentation/screens/privacy_policy_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/signup_flow_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/dashboard/presentation/screens/notifications_screen.dart';
import '../../features/medical_history/models/medical_event.dart';
import '../../features/medical_history/presentation/screens/medical_event_detail_screen.dart';
import '../../features/medical_history/presentation/screens/medical_history_screen.dart';
import '../../features/onboarding/presentation/screens/connect_device_screen.dart';
import '../../features/onboarding/presentation/screens/home_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/personal_details_screen.dart';
import '../../features/profile/presentation/screens/settings_screen.dart';
import '../../features/profile/presentation/screens/wearable_device_screen.dart';
import '../../features/recommendations/presentation/screens/breathing_session_screen.dart';
import '../../features/recommendations/presentation/screens/recommendation_detail_screen.dart';
import '../../features/shell/presentation/screens/main_shell.dart';
import '../../features/vitals/presentation/screens/vital_detail_screen.dart';
import '../../shared/models/vital_sign.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_routes.dart';

/// Central route table for the root [Navigator]. Every named route resolves to
/// a [MaterialPageRoute] here; parameterized routes read `settings.arguments`.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final args = settings.arguments;
    switch (settings.name) {
      // Auth & onboarding.
      case AppRoutes.splash:
        return _page(const SplashScreen(), settings);
      case AppRoutes.home:
        return _page(const HomeScreen(), settings);
      case AppRoutes.login:
        return _page(const LoginScreen(), settings);
      case AppRoutes.signup:
        return _page(const SignupFlowScreen(), settings);
      case AppRoutes.forgotPassword:
        return _page(const ForgotPasswordScreen(), settings);
      case AppRoutes.otp:
        return _page(
          OtpVerificationScreen(email: (args as String?) ?? ''),
          settings,
        );
      case AppRoutes.resetPassword:
        return _page(
          ResetPasswordScreen(resetToken: (args as String?) ?? ''),
          settings,
        );
      case AppRoutes.connectDevice:
        return _page(const ConnectDeviceScreen(), settings);
      case AppRoutes.privacyPolicy:
        return _page(const PrivacyPolicyScreen(), settings);

      // App shell.
      case AppRoutes.mainShell:
        return _page(const MainShell(), settings);

      // Detail / supporting screens.
      case AppRoutes.notifications:
        return _page(const NotificationsScreen(), settings);
      case AppRoutes.vitalDetail:
        return _page(VitalDetailScreen(type: args as VitalType), settings);
      case AppRoutes.recommendationDetail:
        return _page(RecommendationDetailScreen(id: args as String), settings);
      case AppRoutes.breathingSession:
        return _page(const BreathingSessionScreen(), settings);
      case AppRoutes.analytics:
        return _page(const AnalyticsScreen(), settings);
      case AppRoutes.personalDetails:
        return _page(const PersonalDetailsScreen(), settings);
      case AppRoutes.editProfile:
        return _page(const EditProfileScreen(), settings);
      case AppRoutes.settings:
        return _page(const SettingsScreen(), settings);
      case AppRoutes.wearableDevice:
        return _page(const WearableDeviceScreen(), settings);
      case AppRoutes.medicalHistory:
        return _page(const MedicalHistoryScreen(), settings);
      case AppRoutes.medicalEventDetail:
        return _page(
          MedicalEventDetailScreen(event: args as MedicalEvent),
          settings,
        );

      default:
        return _page(_UnknownRoute(name: settings.name), settings);
    }
  }

  static MaterialPageRoute<dynamic> _page(
    Widget child,
    RouteSettings settings,
  ) {
    return MaterialPageRoute<dynamic>(
      builder: (_) => child,
      settings: settings,
    );
  }
}

/// Fallback shown if an unregistered route is ever requested.
class _UnknownRoute extends StatelessWidget {
  const _UnknownRoute({this.name});

  final String? name;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: AppColors.navy),
      body: Center(
        child: Text(
          'Screen not found\n${name ?? ''}',
          textAlign: TextAlign.center,
          style: AppTypography.body,
        ),
      ),
    );
  }
}
