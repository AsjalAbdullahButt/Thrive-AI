import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thrive_ai/shared/widgets/primary_button.dart';

void main() {
  testWidgets('PrimaryButton renders its label and is tappable', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrimaryButton(
            label: 'Get Started',
            onPressed: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.text('Get Started'));
    expect(tapped, isTrue);
  });
}
