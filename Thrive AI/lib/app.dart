import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'core/navigation/root_navigator.dart';
import 'core/routing/app_router.dart';
import 'core/routing/app_routes.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'shared/widgets/offline_banner.dart';

/// Root application widget: theme, initial route and the route generator.
class ThriveApp extends StatefulWidget {
  const ThriveApp({super.key});

  @override
  State<ThriveApp> createState() => _ThriveAppState();
}

class _ThriveAppState extends State<ThriveApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ThemeController.instance.addListener(_onThemeChanged);
    ThemeController.instance.load();
    _applyBrightness();
  }

  @override
  void dispose() {
    ThemeController.instance.removeListener(_onThemeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (ThemeController.instance.mode == ThemeMode.system) {
      _applyBrightness();
    }
  }

  void _onThemeChanged() => _applyBrightness();

  /// Resolves the effective [Brightness] for the current [ThemeMode] and
  /// pushes it into [AppColors] *before* rebuilding, so every screen reads
  /// the right tokens on the very next frame. [forceFullRebuild] ensures
  /// screens already pushed onto the Navigator pick up the change too, not
  /// just the screen currently on top (see its doc comment for why a plain
  /// setState() alone isn't enough here).
  void _applyBrightness() {
    final mode = ThemeController.instance.mode;
    final brightness = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system =>
        SchedulerBinding.instance.platformDispatcher.platformBrightness,
    };
    AppColors.setBrightness(brightness);
    if (mounted) {
      setState(() {});
      forceFullRebuild(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thrive AI',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      scaffoldMessengerKey: rootMessengerKey,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeController.instance.mode,
      initialRoute: AppRoutes.splash,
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
