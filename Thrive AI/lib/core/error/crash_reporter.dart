import 'package:flutter/foundation.dart';

/// Single funnel for uncaught errors captured at the app boundary
/// (Flutter framework errors, uncaught async errors).
abstract final class CrashReporter {
  // TODO: wire to a crash reporting service before real production use
  static void report(Object error, StackTrace? stack) {
    debugPrint('[CrashReporter] Uncaught error: $error');
    if (stack != null) debugPrint(stack.toString());
  }
}
