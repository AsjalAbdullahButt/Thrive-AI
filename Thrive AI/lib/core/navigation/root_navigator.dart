import 'package:flutter/material.dart';

/// Global navigator key for the root [Navigator]. Lets non-widget code (e.g. the
/// API error interceptor on a 401) drive navigation without a [BuildContext].
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

/// Global messenger key so non-widget code (the 401 interceptor) can surface a
/// themed snackbar — e.g. the session-expiry notice — above any screen.
final GlobalKey<ScaffoldMessengerState> rootMessengerKey =
    GlobalKey<ScaffoldMessengerState>();
