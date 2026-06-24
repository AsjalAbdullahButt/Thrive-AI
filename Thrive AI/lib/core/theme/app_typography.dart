import 'package:flutter/widgets.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Named text styles. Headings and labels use Sora; body copy uses DM Sans.
///
/// All-caps labels carry generous letter-spacing (~0.08–0.1em).
abstract final class AppTypography {
  static TextStyle get displayScore => GoogleFonts.sora(
        fontSize: 42,
        fontWeight: FontWeight.w700,
        height: 1.0,
        color: AppColors.textMain,
      );

  static TextStyle get h1 => GoogleFonts.sora(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        height: 1.15,
        color: AppColors.textMain,
      );

  static TextStyle get h2 => GoogleFonts.sora(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.2,
        color: AppColors.textMain,
      );

  static TextStyle get title => GoogleFonts.sora(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.textMain,
      );

  static TextStyle get cardTitle => GoogleFonts.sora(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.textMain,
      );

  static TextStyle get label => GoogleFonts.sora(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.95,
        color: AppColors.textSub,
      );

  static TextStyle get body => GoogleFonts.dmSans(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: AppColors.textSub,
      );

  static TextStyle get bodySmall => GoogleFonts.dmSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: AppColors.textSub,
      );

  static TextStyle get caption => GoogleFonts.dmSans(
        fontSize: 10,
        fontWeight: FontWeight.w500,
        color: AppColors.textLight,
      );

  /// Label for filled gradient buttons (always rendered on a dark surface).
  static TextStyle get button => GoogleFonts.sora(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: AppColors.white,
      );
}
