import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/keyboard_visibility.dart';

void main() {
  group('KeyboardVisibility', () {
    testWidgets(
      'Given KeyboardVisibility, When created, Then renders child',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: KeyboardVisibility(
              child: Text('Test'),
            ),
          ),
        );

        expect(find.text('Test'), findsOneWidget);
      },
    );

    testWidgets(
      'Given KeyboardVisibility with callbacks, When created, Then has callbacks',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: KeyboardVisibility(
              child: const Text('Test'),
              onKeyboardShow: () {},
              onKeyboardHide: () {},
            ),
          ),
        );

        final state = tester.state<KeyboardVisibilityState>(
          find.byType(KeyboardVisibility),
        );

        expect(state, isNotNull);
      },
    );

    testWidgets(
      'Given KeyboardVisibility, When viewInsets appear, '
      'Then onKeyboardShow fires once',
      (tester) async {
        var showCount = 0;
        var hideCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: KeyboardVisibility(
              onKeyboardShow: () => showCount++,
              onKeyboardHide: () => hideCount++,
              child: const Text('Test'),
            ),
          ),
        );

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        tester.binding.handleMetricsChanged();
        await tester.pump();

        expect(showCount, 1);
        expect(hideCount, 0);
      },
    );

    testWidgets(
      'Given KeyboardVisibility with the keyboard shown, When it hides, '
      'Then onKeyboardHide fires',
      (tester) async {
        var showCount = 0;
        var hideCount = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: KeyboardVisibility(
              onKeyboardShow: () => showCount++,
              onKeyboardHide: () => hideCount++,
              child: const Text('Test'),
            ),
          ),
        );

        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        addTearDown(tester.view.resetViewInsets);
        tester.binding.handleMetricsChanged();
        await tester.pump();
        expect(showCount, 1);

        tester.view.viewInsets = FakeViewPadding.zero;
        tester.binding.handleMetricsChanged();
        await tester.pump();
        expect(hideCount, 1);
      },
    );
  });
}
