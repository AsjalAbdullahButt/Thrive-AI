import 'package:flutter/widgets.dart';

/// Global navigator key for the root [Navigator]. Lets non-widget code (e.g. the
/// API error interceptor on a 401) drive navigation without a [BuildContext].
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
