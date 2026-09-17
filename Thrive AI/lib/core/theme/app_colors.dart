import 'package:flutter/material.dart';

/// Central color palette for Thrive AI.
///
/// This is the single source of truth for color. No raw hex values should
/// appear anywhere else in the app — reference these tokens instead.
///
/// Background/surface/text/status tokens are theme-aware: each has a fixed
/// `*Light`/`*Dark` pair plus a stable getter (e.g. [bodyBg]) that resolves
/// to whichever one matches the current app brightness, set via
/// [setBrightness]. This keeps every existing call site (`AppColors.bodyBg`,
/// `AppColors.textMain`, ...) working unchanged while making them react to
/// the active theme. Brand teal/mint and the navy/slate/lavender accent set
/// are decorative colors used on surfaces that are already dark in both
/// themes (gradient headers, snackbars, category tags) — they stay constant.
abstract final class AppColors {
  static Brightness _brightness = Brightness.light;

  /// Set by [ThemeController] (see core/theme/theme_controller.dart) whenever
  /// the resolved app brightness changes, before the app rebuilds.
  static void setBrightness(Brightness brightness) {
    _brightness = brightness;
  }

  static bool get _isDark => _brightness == Brightness.dark;

  // Brand teal — constant across themes.
  static const Color teal = Color(0xFF0ABFBC);
  static const Color tealDark = Color(0xFF089A97);
  static const Color tealLight = Color(0xFFE0FAF9);
  static const Color mint = Color(0xFFA8F0EB);

  // Navy / structure — decorative accents on surfaces that are already dark
  // (gradient headers, snackbars, category tags); constant across themes.
  static const Color navy = Color(0xFF0B1F3A);
  static const Color navyMid = Color(0xFF162D4E);
  static const Color slate = Color(0xFF3D5A80);
  static const Color lavender = Color(0xFFB8C8E8);

  // Surfaces.
  static const Color offWhite = Color(0xFFF4F8FF);
  static const Color white = Color(0xFFFFFFFF);

  static const Color bodyBgLight = Color(0xFFF0F5FC);
  static const Color bodyBgDark = Color(0xFF0A1220);
  static Color get bodyBg => _isDark ? bodyBgDark : bodyBgLight;

  static const Color cardBgLight = Color(0xFFFFFFFF);
  static const Color cardBgDark = Color(0xFF121D33);
  static Color get cardBg => _isDark ? cardBgDark : cardBgLight;

  static const Color borderLight = Color(0xFFDDE8F5);
  static const Color borderDark = Color(0xFF25344F);
  static Color get border => _isDark ? borderDark : borderLight;

  // Text.
  static const Color textMainLight = Color(0xFF0B1F3A);
  static const Color textMainDark = Color(0xFFF0F5FC);
  static Color get textMain => _isDark ? textMainDark : textMainLight;

  static const Color textSubLight = Color(0xFF5A7090);
  static const Color textSubDark = Color(0xFFA8B8D0);
  static Color get textSub => _isDark ? textSubDark : textSubLight;

  static const Color textLightLight = Color(0xFFA0B4C8);
  static const Color textLightDark = Color(0xFF6E80A0);
  static Color get textLight => _isDark ? textLightDark : textLightLight;

  // Status.
  static const Color dangerLight = Color(0xFFFF6B8A);
  static const Color dangerDark = Color(0xFFFF8FA6);
  static Color get danger => _isDark ? dangerDark : dangerLight;

  static const Color warningLight = Color(0xFFFFB347);
  static const Color warningDark = Color(0xFFFFC670);
  static Color get warning => _isDark ? warningDark : warningLight;

  static const Color successLight = Color(0xFF5CE7C0);
  static const Color successDark = Color(0xFF7CEFD1);
  static Color get success => _isDark ? successDark : successLight;
}
