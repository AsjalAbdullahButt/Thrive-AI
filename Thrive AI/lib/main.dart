import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/config/api_base_url_override.dart';
import 'core/error/crash_reporter.dart';
import 'core/network/connectivity_service.dart';

void main() {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      // No-op unless AppConfig.sentryDsn is configured (--dart-define).
      await CrashReporter.init();
      FlutterError.onError = (details) {
        CrashReporter.report(details.exception, details.stack);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        CrashReporter.report(error, stack);
        return true;
      };
      // Begin offline awareness; safe if the plugin is unavailable.
      unawaited(ConnectivityService.instance.start());
      // Load any debug-only API base URL override before ApiClient (a lazy
      // singleton) can be constructed with the compile-time default.
      await ApiBaseUrlOverride.instance.load();
      runApp(const ThriveApp());
    },
    (error, stack) => CrashReporter.report(error, stack),
  );
}
