import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// A lightweight line chart rendered with [CustomPaint] — no chart packages.
/// Draws a smooth gradient-filled trend line for the given [values].
class SimpleLineChart extends StatelessWidget {
  const SimpleLineChart({
    super.key,
    required this.values,
    this.color = AppColors.teal,
    this.height = 150,
    this.unit = '',
  });

  final List<double> values;
  final Color color;
  final double height;

  /// Appended to the current value in the screen-reader description, e.g.
  /// "bpm" — pass '' (the default) when the value has no natural unit.
  final String unit;

  /// A words-only description of the plotted trend, for screen readers (the
  /// [CustomPaint] canvas below carries no semantics of its own).
  String get _semanticLabel {
    if (values.isEmpty) return 'Trend chart, no data yet';
    final latest = values.last;
    final direction = values.length < 2
        ? 'steady'
        : switch (latest.compareTo(values[values.length - 2])) {
            > 0 => 'trending up',
            < 0 => 'trending down',
            _ => 'steady',
          };
    final valueLabel = latest == latest.roundToDouble()
        ? latest.toStringAsFixed(0)
        : latest.toStringAsFixed(1);
    final withUnit = unit.isEmpty ? valueLabel : '$valueLabel $unit';
    return 'Trend chart, currently $withUnit, $direction';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LineChartPainter(values: values, color: color),
          ),
        ),
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  _LineChartPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : maxV - minV;

    const pad = 14.0;
    final chartHeight = size.height - pad * 2;
    final stepX = values.length > 1 ? size.width / (values.length - 1) : 0.0;

    Offset pointAt(int i) {
      final norm = (values[i] - minV) / range;
      final y = pad + (1 - norm) * chartHeight;
      return Offset(i * stepX, y);
    }

    final points = [for (var i = 0; i < values.length; i++) pointAt(i)];

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final midX = (prev.dx + curr.dx) / 2;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final last = points.last;
    canvas.drawCircle(last, 5, Paint()..color = color);
    canvas.drawCircle(
      last,
      5,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_LineChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
