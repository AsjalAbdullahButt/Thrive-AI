import 'package:flutter/material.dart';

/// A soft radial "glow blob" used to decorate gradient headers. Faint by
/// design and never interactive.
class GlowBlob extends StatelessWidget {
  const GlowBlob({
    super.key,
    required this.color,
    required this.size,
    this.opacity = 0.22,
  });

  final Color color;
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
