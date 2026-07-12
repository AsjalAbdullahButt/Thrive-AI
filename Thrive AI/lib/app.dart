import 'package:flutter/material.dart';

import 'core/navigation/root_navigator.dart';
import 'core/routing/app_router.dart';
import 'core/routing/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/offline_banner.dart';

/// Root application widget: theme, initial route and the route generator.
class ThriveApp extends StatelessWidget {
  const ThriveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thrive AI',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootMessengerKey,
      theme: AppTheme.light,
      initialRoute: AppRoutes.privacyPolicy,
      onGenerateRoute: AppRouter.onGenerateRoute,
      // App-level offline banner sits above every screen (collapses when online).
      builder: (context, child) => Column(
        children: [
          const OfflineBanner(),
          Expanded(child: child ?? const SizedBox.shrink()),
        ],
      ),
    );
  }
}
