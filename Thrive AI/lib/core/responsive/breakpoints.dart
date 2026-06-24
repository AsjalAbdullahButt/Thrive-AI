/// Layout breakpoints and content sizing constants.
abstract final class Breakpoints {
  /// At or above this width we treat the device as a tablet / large screen.
  static const double tablet = 600;

  /// Below this width is considered a small phone.
  static const double smallPhone = 360;

  /// Main content is centered and capped at this width on large screens so it
  /// never stretches edge-to-edge.
  static const double contentMaxWidth = 480;
}
