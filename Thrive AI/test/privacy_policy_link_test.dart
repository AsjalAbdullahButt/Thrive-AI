// Verifies the sign-up terms checkbox splits taps correctly: the "Privacy
// Policy" span's recognizer opens the real in-app screen via the real route
// table, while the rest of the label's recognizer only toggles acceptance
// and does not navigate. Traverses the InlineSpan tree directly (rather than
// tapping by pixel offset) since RichText hit-testing by substring position
// isn't exposed by the standard finder API.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:thrive_ai/core/routing/app_router.dart';
import 'package:thrive_ai/features/auth/presentation/screens/privacy_policy_screen.dart';
import 'package:thrive_ai/features/auth/presentation/widgets/signup_step_three.dart';

InlineSpan? _findSpan(InlineSpan span, bool Function(InlineSpan) test) {
  if (test(span)) return span;
  final s = span;
  if (s is TextSpan && s.children != null) {
    for (final child in s.children!) {
      final found = _findSpan(child, test);
      if (found != null) return found;
    }
  }
  return null;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Widget harness({
    required bool termsAccepted,
    required ValueChanged<bool> onTermsChanged,
  }) {
    return MaterialApp(
      onGenerateRoute: AppRouter.onGenerateRoute,
      home: Scaffold(
        body: SignupStepThree(
          ageController: TextEditingController(),
          selectedGender: null,
          onGenderChanged: (_) {},
          termsAccepted: termsAccepted,
          onTermsChanged: onTermsChanged,
        ),
      ),
    );
  }

  RichText termsRichText(WidgetTester tester) {
    final finder = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('Privacy Policy'),
    );
    expect(finder, findsOneWidget);
    return tester.widget<RichText>(finder);
  }

  testWidgets('tapping the "Privacy Policy" span opens PrivacyPolicyScreen', (
    tester,
  ) async {
    var toggled = false;
    await tester.pumpWidget(
      harness(termsAccepted: false, onTermsChanged: (_) => toggled = true),
    );

    final richText = termsRichText(tester);
    final span = _findSpan(
      richText.text,
      (s) => s is TextSpan && s.text == 'Privacy Policy',
    );
    expect(span, isNotNull, reason: 'no "Privacy Policy" span found');
    final recognizer = (span! as TextSpan).recognizer as TapGestureRecognizer?;
    expect(recognizer, isNotNull, reason: 'span has no tap recognizer');

    recognizer!.onTap!();
    await tester.pumpAndSettle();

    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    // SectionTitle renders its label upper-cased.
    expect(find.text('OVERVIEW'), findsOneWidget);
    expect(find.text('THIRD-PARTY AI PROCESSING'), findsOneWidget);
    expect(toggled, isFalse);
  });

  testWidgets('tapping the rest of the label toggles acceptance, not navigation', (
    tester,
  ) async {
    var toggled = false;
    await tester.pumpWidget(
      harness(termsAccepted: false, onTermsChanged: (v) => toggled = v),
    );

    final richText = termsRichText(tester);
    final span = _findSpan(
      richText.text,
      (s) => s is TextSpan && s.text == 'I agree to the Terms of Service and ',
    );
    expect(span, isNotNull, reason: 'no lead-in span found');
    final recognizer = (span! as TextSpan).recognizer as TapGestureRecognizer?;
    expect(recognizer, isNotNull, reason: 'span has no tap recognizer');

    recognizer!.onTap!();
    await tester.pump();

    expect(toggled, isTrue);
    expect(find.byType(PrivacyPolicyScreen), findsNothing);
  });
}
