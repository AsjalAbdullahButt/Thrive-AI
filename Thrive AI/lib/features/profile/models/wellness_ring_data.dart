import 'package:flutter/material.dart';

/// One ring in the profile's wellness overview.
class WellnessRingData {
  const WellnessRingData({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;

  /// Score out of 100.
  final int value;
  final Color color;
}
