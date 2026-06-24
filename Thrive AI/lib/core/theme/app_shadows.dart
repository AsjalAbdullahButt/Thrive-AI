import 'package:flutter/material.dart';

/// Elevation tokens. Two soft navy-tinted shadows used across all cards.
abstract final class AppShadows {
  /// shadow — rgba(11,31,58,0.10), blur 24, y 4.
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x1A0B1F3A),
      blurRadius: 24,
      offset: Offset(0, 4),
    ),
  ];

  /// shadowSm — rgba(11,31,58,0.07), blur 10, y 2.
  static const List<BoxShadow> small = [
    BoxShadow(
      color: Color(0x120B1F3A),
      blurRadius: 10,
      offset: Offset(0, 2),
    ),
  ];
}
