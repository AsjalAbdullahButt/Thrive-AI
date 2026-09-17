// ignore_for_file: prefer_const_constructors
// Screens are deliberately constructed non-const in `onGenerateRoute`: a
// `const` instance is canonicalized (the same object every time it's
// evaluated), which would defeat the live dark-mode refresh in `_page` below
// via the identical-instance fast path in `Element.updateChild`.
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
import '../theme/theme_controller.dart';
import 'app_routes.dart';

/// Central route table for the root [Navigator]. Every named route resolves to
/// a [MaterialPageRoute] here; parameterized routes read `settings.arguments`.
abstract final class AppRouter {
  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final args = settings.arguments;
    switch (settings.name) {
      // Auth & onboarding.
      case AppRoutes.splash:
        return _page((_) => SplashScreen(), settings);
      case AppRoutes.home:
        return _page((_) => HomeScreen(), settings);
      case AppRoutes.login:
        return _page((_) => LoginScreen(), settings);
      case AppRoutes.signup:
        return _page((_) => SignupFlowScreen(), settings);
      case AppRoutes.forgotPassword:
        return _page((_) => ForgotPasswordScreen(), settings);
      case AppRoutes.otp:
        return _page(
          (_) => OtpVerificationScreen(email: (args as String?) ?? ''),
          settings,
        );
      case AppRoutes.resetPassword:
        return _page(
          (_) => ResetPasswordScreen(resetToken: (args as String?) ?? ''),
          settings,
        );
      case AppRoutes.connectDevice:
        return _page((_) => ConnectDeviceScreen(), settings);
      case AppRoutes.privacyPolicy:
        return _page((_) => PrivacyPolicyScreen(), settings);

      // App shell.
      case AppRoutes.mainShell:
        return _page((_) => MainShell(), settings);

      // Detail / supporting screens.
      case AppRoutes.notifications:
        return _page((_) => NotificationsScreen(), settings);
      case AppRoutes.vitalDetail:
        return _page(
          (_) => VitalDetailScreen(type: args as VitalType),
          settings,
        );
      case AppRoutes.recommendationDetail:
        return _page(
          (_) => RecommendationDetailScreen(id: args as String),
          settings,
        );
      case AppRoutes.breathingSession:
        return _page((_) => BreathingSessionScreen(), settings);
      case AppRoutes.analytics:
        return _page((_) => AnalyticsScreen(), settings);
      case AppRoutes.personalDetails:
        return _page((_) => PersonalDetailsScreen(), settings);
      case AppRoutes.editProfile:
        return _page((_) => EditProfileScreen(), settings);
      case AppRoutes.settings:
        return _page((_) => SettingsScreen(), settings);
      case AppRoutes.wearableDevice:
        return _page((_) => WearableDeviceScreen(), settings);
      case AppRoutes.medicalHistory:
        return _page((_) => MedicalHistoryScreen(), settings);
      case AppRoutes.medicalEventDetail:
        return _page(
          (_) => MedicalEventDetailScreen(event: args as MedicalEvent),
          settings,
        );

      default:
        return _page((_) => _UnknownRoute(name: settings.name), settings);
    }
  }

  /// Wraps every route's content in a [ListenableBuilder] tied to
  /// [ThemeController]. [ModalRoute] caches the widget a route's builder
  /// returns for the life of that route (so it survives unrelated ancestor
  /// rebuilds) — without this, an already-pushed screen's `AppColors.xxx`
  /// reads would freeze at whatever they were when the route was first
  /// built, and toggling dark mode wouldn't visibly affect any screen
  /// already on the stack. [builder] must construct a fresh (non-const)
  /// widget instance each call, or that same freeze happens one level down:
  /// the identical-instance fast path in [Element.updateChild] skips
  /// rebuilding a child whose new widget is `==` the old one.
  ///
  /// Uses a shared slide+fade [PageRouteBuilder] instead of the platform
  /// default so every push/pop in the app feels the same — this replaces
  /// [MaterialPageRoute]'s per-platform transition (including iOS's
  /// interactive edge-swipe-back gesture), a deliberate trade-off for a
  /// consistent, brand-controlled motion instead of platform convention.
  static PageRouteBuilder<dynamic> _page(
    WidgetBuilder builder,
    RouteSettings settings,
  ) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 250),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (context, animation, secondaryAnimation) =>
          ListenableBuilder(
            listenable: ThemeController.instance,
            builder: (context, _) => builder(context),
          ),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position:
                Tween<Offset>(
                  begin: const Offset(0.05, 0),
                  end: Offset.zero,
                ).animate(curved),
            child: child,
          ),
        );
      },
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
