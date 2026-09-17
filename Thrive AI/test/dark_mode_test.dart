// Verifies that toggling ThemeController live-updates already-built screens
// (including ones pushed onto the Navigator) without a widget-tree restart,
// and that AppColors resolves the correct light/dark pair.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/theme/app_colors.dart';
import 'package:thrive_ai/core/theme/app_theme.dart';
import 'package:thrive_ai/core/theme/theme_controller.dart';

class _Harness extends StatefulWidget {
  const _Harness();

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  @override
  void initState() {
    super.initState();
    ThemeController.instance.addListener(_onChange);
  }

  @override
  void dispose() {
    ThemeController.instance.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    AppColors.setBrightness(
      ThemeController.instance.mode == ThemeMode.dark
          ? Brightness.dark
          : Brightness.light,
    );
    setState(() {});
    forceFullRebuild(context);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ThemeController.instance.mode,
      home: const _RootScreen(),
    );
  }
}

class _RootScreen extends StatelessWidget {
  const _RootScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const _PushedScreen()),
          ),
          child: const Text('push'),
        ),
      ),
    );
  }
}

class _PushedScreen extends StatelessWidget {
  const _PushedScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        key: const Key('card'),
        color: AppColors.cardBg,
        child: Text('body', style: TextStyle(color: AppColors.textMain)),
      ),
    );
  }
}

Color _colorOf(WidgetTester tester) =>
    (tester.widget(find.byKey(const Key('card'))) as Container).color!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  // In-memory mock for flutter_secure_storage so ThemeController's
  // persistence works headless (same pattern as auth_refresh_test.dart).
  final store = <String, String>{};
  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async {
        switch (call.method) {
          case 'write':
            store[call.arguments['key'] as String] =
                call.arguments['value'] as String;
            return null;
          case 'read':
            return store[call.arguments['key'] as String];
          case 'delete':
            store.remove(call.arguments['key'] as String);
            return null;
          default:
            return null;
        }
      },
    );
    await ThemeController.instance.setMode(ThemeMode.light);
    AppColors.setBrightness(Brightness.light);
  });

  testWidgets(
    'toggling ThemeController live-updates an already-pushed screen',
    (tester) async {
      await tester.pumpWidget(const _Harness());
      await tester.tap(find.text('push'));
      await tester.pumpAndSettle(
        const Duration(milliseconds: 50),
        EnginePhase.sendSemanticsUpdate,
        const Duration(seconds: 10),
      );

      expect(_colorOf(tester), AppColors.cardBgLight);

      await ThemeController.instance.setMode(ThemeMode.dark);
      await tester.pump();

      expect(_colorOf(tester), AppColors.cardBgDark);

      await ThemeController.instance.setMode(ThemeMode.light);
      await tester.pump();

      expect(_colorOf(tester), AppColors.cardBgLight);
    },
  );
}
