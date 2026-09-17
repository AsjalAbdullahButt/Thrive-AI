import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../models/trend_point.dart';

/// An area + line trend chart for the analytics screen, drawn with
/// [CustomPaint]. Optionally renders x-axis labels beneath the plot.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.points,
    this.color = AppColors.teal,
    this.height = 170,
    this.showLabels = true,
  });

  final List<TrendPoint> points;
  final Color color;
  final double height;
  final bool showLabels;

  /// A words-only description of the plotted trend, for screen readers (the
  /// [CustomPaint] canvas below carries no semantics of its own).
  String get _semanticLabel {
    if (points.isEmpty) return 'Trend chart, no data yet';
    final latest = points.last;
    final direction = points.length < 2
        ? 'steady'
        : switch (latest.value.compareTo(points[points.length - 2].value)) {
            > 0 => 'trending up',
            < 0 => 'trending down',
            _ => 'steady',
          };
    return 'Trend chart, currently ${latest.value.round()}, $direction';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Semantics(
          label: _semanticLabel,
          child: ExcludeSemantics(
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: CustomPaint(
                painter: _TrendPainter(
                  values: [for (final p in points) p.value],
                  color: color,
                ),
              ),
            ),
          ),
        ),
        if (showLabels && points.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              for (final p in points)
                Expanded(
                  child: Text(
                    p.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: AppTypography.caption,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final range = (maxV - minV).abs() < 0.001 ? 1.0 : maxV - minV;

    const pad = 12.0;
    final chartHeight = size.height - pad * 2;
    final stepX = values.length > 1 ? size.width / (values.length - 1) : 0.0;

    Offset pointAt(int i) {
      final norm = (values[i] - minV) / range;
      return Offset(i * stepX, pad + (1 - norm) * chartHeight);
    }

    // Faint baseline.
    canvas.drawLine(
      Offset(0, size.height - pad),
      Offset(size.width, size.height - pad),
      Paint()..color = AppColors.border,
    );

    final points = [for (var i = 0; i < values.length; i++) pointAt(i)];

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final midX = (prev.dx + curr.dx) / 2;
      line.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fill = Path.from(line)
      ..lineTo(points.last.dx, size.height)
      ..lineTo(points.first.dx, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.26),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}
