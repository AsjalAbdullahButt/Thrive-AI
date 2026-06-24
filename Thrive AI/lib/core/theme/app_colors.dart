import 'package:flutter/material.dart';

/// Central color palette for Thrive AI.
///
/// This is the single source of truth for color. No raw hex values should
/// appear anywhere else in the app — reference these tokens instead.
abstract final class AppColors {
  // Brand teal.
  static const Color teal = Color(0xFF0ABFBC);
  static const Color tealDark = Color(0xFF089A97);
  static const Color tealLight = Color(0xFFE0FAF9);
  static const Color mint = Color(0xFFA8F0EB);

  // Navy / structure.
  static const Color navy = Color(0xFF0B1F3A);
  static const Color navyMid = Color(0xFF162D4E);
  static const Color slate = Color(0xFF3D5A80);
  static const Color lavender = Color(0xFFB8C8E8);

  // Surfaces.
  static const Color offWhite = Color(0xFFF4F8FF);
  static const Color white = Color(0xFFFFFFFF);
  static const Color bodyBg = Color(0xFFF0F5FC);
  static const Color cardBg = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFDDE8F5);

  // Text.
  static const Color textMain = Color(0xFF0B1F3A);
  static const Color textSub = Color(0xFF5A7090);
  static const Color textLight = Color(0xFFA0B4C8);

  // Status.
  static const Color danger = Color(0xFFFF6B8A);
  static const Color warning = Color(0xFFFFB347);
  static const Color success = Color(0xFF5CE7C0);
}
