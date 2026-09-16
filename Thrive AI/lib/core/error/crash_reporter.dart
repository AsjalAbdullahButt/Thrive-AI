import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../config/app_config.dart';

/// Single funnel for uncaught errors captured at the app boundary
/// (Flutter framework errors, uncaught async errors). Always logs locally;
/// additionally forwards to Sentry once [init] has activated it (mirrors the
/// backend's SENTRY_DSN gating — see backend/app/observability.py). With no
/// DSN configured, Sentry forwarding stays a no-op and only the local log
/// line runs.
abstract final class CrashReporter {
  static bool _sentryActive = false;

  /// Initialises Sentry iff [AppConfig.sentryDsn] is set. Call once at
  /// startup, before the first error might need forwarding.
  static Future<void> init() async {
    const dsn = AppConfig.sentryDsn;
    if (dsn.isEmpty) return;
    await SentryFlutter.init((options) {
      options.dsn = dsn;
      options.tracesSampleRate = 0.0;
    });
    _sentryActive = true;
  }

  static void report(Object error, StackTrace? stack) {
    debugPrint('[CrashReporter] Uncaught error: $error');
    if (stack != null) debugPrint(stack.toString());
    if (_sentryActive) {
      unawaited(Sentry.captureException(error, stackTrace: stack));
    }
  }
}
