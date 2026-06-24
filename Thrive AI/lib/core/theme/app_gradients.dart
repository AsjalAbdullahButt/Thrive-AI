import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Reusable gradients. CSS angles are approximated with [Alignment] vectors.
abstract final class AppGradients {
  /// Primary button / send / center-nav — 135°, teal → darker teal.
  static const LinearGradient primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0ABFBC), Color(0xFF07A8A5)],
  );

  /// Navy header / hero — 160°, navy → navyMid → deep blue.
  static const LinearGradient navyHeader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B1F3A), Color(0xFF162D4E), Color(0xFF1A3D6E)],
  );

  /// Teal-navy header (Signup, Medical) — 160°.
  static const LinearGradient tealNavyHeader = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0A3352), Color(0xFF07596E)],
  );

  /// Logo mark / avatars / rings — 135°, teal → mint.
  static const LinearGradient logoMark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.teal, AppColors.mint],
  );
}
