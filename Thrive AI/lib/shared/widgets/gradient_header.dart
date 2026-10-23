import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_gradients.dart';
import 'glow_blob.dart';

/// The shared decorative header used at the top of (almost) every screen.
///
/// Paints a gradient, overlays two faint teal/mint glow blobs offset off the
/// edges, and lays out [child] within a top-safe padded area. Reuse this on
/// every navy / teal header so they stay visually identical.
class GradientHeader extends StatelessWidget {
  const GradientHeader({
    super.key,
    required this.child,
    this.gradient = AppGradients.navyHeader,
    this.borderRadius = const BorderRadius.vertical(
      bottom: Radius.circular(28),
    ),
    this.padding,
  });

  final Widget child;
  final LinearGradient gradient;
  final BorderRadiusGeometry borderRadius;
  final EdgeInsetsGeometry? padding;

  /// A standardized circular header button (back arrows, bell, etc.) so every
  /// header affordance looks identical across the app.
  static Widget iconButton({
    required IconData icon,
    required VoidCallback onTap,
    required String label,
    bool showDot = false,
  }) {
    return _HeaderIconButton(
      icon: icon,
      onTap: onTap,
      showDot: showDot,
      label: label,
    );
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    // Always span the available width: inside a center-aligned Column the
    // header would otherwise shrink-wrap to its content.
    return SizedBox(
      width: double.infinity,
      child: ClipRRect(
        borderRadius: borderRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: gradient),
          child: Stack(
            children: [
              const Positioned(
                top: -40,
                right: -30,
                child: GlowBlob(
                  color: AppColors.teal,
                  size: 190,
                  opacity: 0.24,
                ),
              ),
              const Positioned(
                bottom: -70,
                left: -50,
                child: GlowBlob(
                  color: AppColors.mint,
                  size: 210,
                  opacity: 0.16,
                ),
              ),
              Padding(
                padding:
                    padding ?? EdgeInsets.fromLTRB(20, topInset + 16, 20, 24),
                child: SizedBox(width: double.infinity, child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.onTap,
    required this.showDot,
    required this.label,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool showDot;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: AppColors.white.withValues(alpha: 0.12),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, color: AppColors.white, size: 20),
                if (showDot)
                  Positioned(
                    top: 10,
                    right: 11,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
