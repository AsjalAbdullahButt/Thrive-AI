import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/error/crash_reporter.dart';
import 'core/network/connectivity_service.dart';

void main() {
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      FlutterError.onError = (details) {
        CrashReporter.report(details.exception, details.stack);
      };
      PlatformDispatcher.instance.onError = (error, stack) {
        CrashReporter.report(error, stack);
        return true;
      };
      // Begin offline awareness; safe if the plugin is unavailable.
      ConnectivityService.instance.start();
      runApp(const ThriveApp());
    },
    (error, stack) => CrashReporter.report(error, stack),
  );
}
