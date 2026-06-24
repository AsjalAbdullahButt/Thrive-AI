import 'package:flutter/widgets.dart';

import 'breakpoints.dart';

/// Convenience accessors for sizing without scattering [MediaQuery] calls.
extension ResponsiveContext on BuildContext {
  Size get screenSize => MediaQuery.sizeOf(this);
  double get screenWidth => MediaQuery.sizeOf(this).width;
  double get screenHeight => MediaQuery.sizeOf(this).height;

  /// Whether the current width is tablet-sized or larger.
  bool get isTablet => screenWidth >= Breakpoints.tablet;

  /// Whether the current width is a small phone.
  bool get isSmallPhone => screenWidth < Breakpoints.smallPhone;

  /// A fraction of the available screen width.
  double w(double fraction) => screenWidth * fraction;

  /// A fraction of the available screen height.
  double h(double fraction) => screenHeight * fraction;
}

/// Centers its [child] and caps its width on large screens so primary content
/// never stretches edge-to-edge on tablets. Headers and bottom navigation are
/// expected to span full width and should not be wrapped in this.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = Breakpoints.contentMaxWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
