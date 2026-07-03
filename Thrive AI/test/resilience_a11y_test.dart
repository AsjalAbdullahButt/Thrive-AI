// Phase-10 verification: chat character cap + send gating, the confirmation
// dialog, and the one-shot session-expiry reason.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:thrive_ai/core/auth/auth_session.dart';
import 'package:thrive_ai/features/chat/presentation/widgets/chat_input_bar.dart';
import 'package:thrive_ai/shared/widgets/confirm_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('ChatInputBar', () {
    testWidgets('counts chars and gates send on empty / over-limit', (
      tester,
    ) async {
      final controller = TextEditingController();
      var sends = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChatInputBar(
              controller: controller,
              onSend: () => sends++,
              onMic: () {},
              isListening: false,
            ),
          ),
        ),
      );

      // Empty -> send is a no-op.
      await tester.tap(find.byIcon(LucideIcons.send));
      await tester.pump();
      expect(sends, 0);

      // With text -> counter shows and send fires.
      controller.text = 'hello';
      await tester.pump();
      expect(find.text('5/4000'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.send));
      await tester.pump();
      expect(sends, 1);

      // Over the cap -> send disabled again.
      controller.text = 'a' * 4001;
      await tester.pump();
      expect(find.text('4001/4000'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.send));
      await tester.pump();
      expect(sends, 1);
    });
  });

  testWidgets('showConfirmDialog returns true on confirm', (tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showConfirmDialog(
                  context,
                  title: 'Log out?',
                  message: 'Are you sure?',
                  confirmLabel: 'Log Out',
                  destructive: true,
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  group('AuthSession session-expiry', () {
    setUp(() {
      // Stub the secure-storage channel so signOut's clear() succeeds in tests.
      const channel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async => null);
    });

    test('expiredReason is set on expiry and consumed once', () async {
      await AuthSession.instance.signOut(expired: true);
      final first = AuthSession.instance.consumeExpiredReason();
      final second = AuthSession.instance.consumeExpiredReason();
      expect(first, isNotNull);
      expect(first, contains('expired'));
      expect(second, isNull); // one-shot
    });
  });
}
