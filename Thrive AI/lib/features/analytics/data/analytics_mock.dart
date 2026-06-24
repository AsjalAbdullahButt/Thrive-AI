import '../../../shared/models/vital_sign.dart';
import '../models/trend_point.dart';

/// Hardcoded analytics datasets for the trends screen, keyed by period.
abstract final class AnalyticsMock {
  static List<TrendPoint> wellness(ChartPeriod period) =>
      _series(period, _wellnessWeek, _wellnessMonth, _wellnessQuarter);

  static List<TrendPoint> stress(ChartPeriod period) =>
      _series(period, _stressWeek, _stressMonth, _stressQuarter);

  static List<TrendPoint> sleep(ChartPeriod period) =>
      _series(period, _sleepWeek, _sleepMonth, _sleepQuarter);

  static List<TrendPoint> _series(
    ChartPeriod period,
    List<double> week,
    List<double> month,
    List<double> quarter,
  ) {
    final values = switch (period) {
      ChartPeriod.week => week,
      ChartPeriod.month => month,
      ChartPeriod.quarter => quarter,
    };
    final labels = switch (period) {
      ChartPeriod.week => _weekLabels,
      ChartPeriod.month => _monthLabels,
      ChartPeriod.quarter => _quarterLabels,
    };
    return [
      for (var i = 0; i < values.length; i++)
        TrendPoint(label: labels[i % labels.length], value: values[i]),
    ];
  }

  static const _weekLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _monthLabels = ['W1', 'W2', 'W3', 'W4', 'W5', 'W6', 'W7', 'W8'];
  static const _quarterLabels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const List<double> _wellnessWeek = [72, 75, 70, 78, 74, 80, 78];
  static const List<double> _wellnessMonth = [70, 73, 72, 76, 74, 77, 78, 79];
  static const List<double> _wellnessQuarter = [
    65,
    68,
    70,
    72,
    71,
    74,
    73,
    76,
    75,
    77,
    78,
    78,
  ];

  static const List<double> _stressWeek = [55, 52, 60, 48, 58, 45, 42];
  static const List<double> _stressMonth = [58, 54, 52, 50, 48, 46, 44, 42];
  static const List<double> _stressQuarter = [
    62,
    60,
    58,
    57,
    55,
    52,
    50,
    48,
    46,
    45,
    43,
    42,
  ];

  static const List<double> _sleepWeek = [6.8, 7.2, 7.5, 6.5, 7.0, 8.1, 7.2];
  static const List<double> _sleepMonth = [
    7.0,
    7.2,
    6.9,
    7.4,
    7.1,
    6.7,
    7.3,
    7.2,
  ];
  static const List<double> _sleepQuarter = [
    7.1,
    7.0,
    7.3,
    6.9,
    7.2,
    7.4,
    7.0,
    7.1,
    7.2,
    6.8,
    7.3,
    7.2,
  ];
}
