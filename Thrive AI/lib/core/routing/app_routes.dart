/// Named route identifiers for the root [Navigator].
abstract final class AppRoutes {
  // Auth & onboarding.
  static const String splash = '/';
  static const String home = '/home';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgotPassword = '/forgot-password';
  static const String otp = '/otp';
  static const String resetPassword = '/reset-password';
  static const String connectDevice = '/connect-device';
  static const String privacyPolicy = '/privacy-policy';

  // App shell (hosts the four persistent tabs).
  static const String mainShell = '/main';

  // Pushed detail / supporting screens.
  static const String notifications = '/notifications';
  static const String vitalDetail = '/vital-detail';
  static const String recommendationDetail = '/recommendation-detail';
  static const String breathingSession = '/breathing-session';
  static const String analytics = '/analytics';
  static const String personalDetails = '/personal-details';
  static const String editProfile = '/edit-profile';
  static const String settings = '/settings';
  static const String wearableDevice = '/wearable-device';
  static const String medicalHistory = '/medical-history';
  static const String medicalEventDetail = '/medical-event-detail';
}
