import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The kinds of vital signs the app tracks. Used to parameterize the shared
/// vital detail screen so a single screen renders heart rate, sleep or HRV.
enum VitalType { heartRate, sleep, hrv }

/// Health status of a vital reading, mapped to a color in the UI layer.
enum VitalStatus { optimal, normal, watch, alert }

/// A time period used by trend charts across the app.
enum ChartPeriod { week, month, quarter }

/// A single historical reading shown in "recent readings" lists.
class VitalReading {
  const VitalReading({required this.label, required this.value});

  final String label;
  final double value;
}

/// A vital sign with its current value, healthy range and trend history.
class VitalSign {
  const VitalSign({
    required this.type,
    required this.emoji,
    required this.title,
    required this.value,
    required this.unit,
    required this.status,
    required this.statusLabel,
    required this.normalLow,
    required this.normalHigh,
    required this.note,
    required this.recent,
    required this.series7d,
    required this.series1m,
    required this.series3m,
    this.isDemo = true,
  });

  final VitalType type;
  final String emoji;
  final String title;
  final double value;
  final String unit;
  final VitalStatus status;
  final String statusLabel;
  final double normalLow;
  final double normalHigh;
  final String note;
  final List<VitalReading> recent;
  final List<double> series7d;
  final List<double> series1m;
  final List<double> series3m;

  /// True when this vital's numbers are sample/demo content rather than a live
  /// reading. Defaults true because every constructed [VitalSign] starts from
  /// mock presentation; callers flip it false via [copyWith] when they inject a
  /// real measured value.
  final bool isDemo;

  /// Returns a copy with selected fields overridden. Used to inject live values
  /// (e.g. HR/HRV from the latest reading) while keeping the mock presentation
  /// (emoji, title, unit, healthy range) unchanged.
  VitalSign copyWith({
    double? value,
    VitalStatus? status,
    String? statusLabel,
    List<VitalReading>? recent,
    List<double>? series7d,
    List<double>? series1m,
    List<double>? series3m,
    bool? isDemo,
  }) {
    return VitalSign(
      type: type,
      emoji: emoji,
      title: title,
      value: value ?? this.value,
      unit: unit,
      status: status ?? this.status,
      statusLabel: statusLabel ?? this.statusLabel,
      normalLow: normalLow,
      normalHigh: normalHigh,
      note: note,
      recent: recent ?? this.recent,
      series7d: series7d ?? this.series7d,
      series1m: series1m ?? this.series1m,
      series3m: series3m ?? this.series3m,
      isDemo: isDemo ?? this.isDemo,
    );
  }

  /// Formatted value without trailing zeros (72 -> "72", 7.2 -> "7.2").
  String get valueLabel => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(1);

  List<double> seriesFor(ChartPeriod period) => switch (period) {
    ChartPeriod.week => series7d,
    ChartPeriod.month => series1m,
    ChartPeriod.quarter => series3m,
  };
}

/// Maps a [VitalStatus] to its semantic color from the design tokens.
extension VitalStatusColor on VitalStatus {
  Color get color => switch (this) {
    VitalStatus.optimal => AppColors.success,
    VitalStatus.normal => AppColors.teal,
    VitalStatus.watch => AppColors.warning,
    VitalStatus.alert => AppColors.danger,
  };
}
