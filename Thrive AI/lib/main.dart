import 'package:flutter/material.dart';

import 'app.dart';
import 'core/network/connectivity_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Begin offline awareness; safe if the plugin is unavailable.
  ConnectivityService.instance.start();
  runApp(const ThriveApp());
}
