import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';

/// A single shimmering placeholder shape. Screens compose several of these
/// (rows, circles, bars) into a skeleton that mirrors their real content's
/// layout, instead of a generic gray box or a spinner.
class SkeletonLoader extends StatelessWidget {
  const SkeletonLoader({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
    this.baseColor,
    this.highlightColor,
  });

  /// A circular placeholder (avatars, icon slots, ring gauges).
  const SkeletonLoader.circle({
    super.key,
    required double size,
    this.baseColor,
    this.highlightColor,
  }) : width = size,
       height = size,
       borderRadius = null,
       shape = BoxShape.circle;

  /// For placement on a dark surface (e.g. inside [GradientHeader]) where the
  /// default light-on-light shimmer colors wouldn't be visible.
  const SkeletonLoader.onDark({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
  }) : baseColor = const Color.fromRGBO(255, 255, 255, 0.16),
       highlightColor = const Color.fromRGBO(255, 255, 255, 0.32);

  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final BoxShape shape;
  final Color? baseColor;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: baseColor ?? AppColors.border,
      highlightColor: highlightColor ?? AppColors.cardBg,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: baseColor ?? AppColors.border,
          shape: shape,
          borderRadius: shape == BoxShape.circle
              ? null
              : (borderRadius ?? AppRadii.smallRadius),
        ),
      ),
    );
  }
}
