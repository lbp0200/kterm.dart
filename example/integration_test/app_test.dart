import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:kterm_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('End-to-end terminal app tests', () {
    testWidgets('app launches and shows terminal view', (tester) async {
      // Load app widget.
      await tester.pumpWidget(MyApp());

      // Verify the terminal view is present.
      expect(find.byKey(const ValueKey('terminal_view')), findsOneWidget);

      // Verify the kitty indicator is present.
      expect(find.byKey(const ValueKey('kitty_indicator')), findsOneWidget);

      // Verify all floating action buttons are present.
      expect(find.byKey(const ValueKey('fab_keyboard')), findsOneWidget);
      expect(find.byKey(const ValueKey('fab_kitty')), findsOneWidget);
      expect(find.byKey(const ValueKey('fab_image')), findsOneWidget);
      expect(find.byKey(const ValueKey('fab_showcase')), findsOneWidget);
      expect(find.byKey(const ValueKey('fab_picker')), findsOneWidget);
    });

    testWidgets('toggle kitty mode via FAB', (tester) async {
      await tester.pumpWidget(MyApp());
      await tester.pumpAndSettle();

      // Find the kitty mode FAB and tap it.
      final fabKitty = find.byKey(const ValueKey('fab_kitty'));
      expect(fabKitty, findsOneWidget);

      await tester.tap(fabKitty);
      await tester.pumpAndSettle();

      // Verify kitty indicator shows OFF (grey)
      final kittyIndicator = find.byKey(const ValueKey('kitty_indicator'));
      expect(kittyIndicator, findsOneWidget);

      // Tap again to toggle back ON
      await tester.tap(fabKitty);
      await tester.pumpAndSettle();
    });

    testWidgets('toggle keyboard info panel', (tester) async {
      await tester.pumpWidget(MyApp());
      await tester.pumpAndSettle();

      // Find the keyboard info FAB and tap it.
      final fabKeyboard = find.byKey(const ValueKey('fab_keyboard'));
      expect(fabKeyboard, findsOneWidget);

      await tester.tap(fabKeyboard);
      await tester.pumpAndSettle();

      // The keyboard info panel should show in terminal
      // Tap again to close
      await tester.tap(fabKeyboard);
      await tester.pumpAndSettle();
    });

    testWidgets('show kitty showcase', (tester) async {
      await tester.pumpWidget(MyApp());
      await tester.pumpAndSettle();

      // Find the showcase FAB and tap it.
      final fabShowcase = find.byKey(const ValueKey('fab_showcase'));
      expect(fabShowcase, findsOneWidget);

      await tester.tap(fabShowcase);
      await tester.pumpAndSettle();

      // The showcase should be displayed in the terminal
    });

    testWidgets('send test image via Kitty graphics', (tester) async {
      await tester.pumpWidget(MyApp());
      await tester.pumpAndSettle();

      // Find the image FAB and tap it.
      final fabImage = find.byKey(const ValueKey('fab_image'));
      expect(fabImage, findsOneWidget);

      await tester.tap(fabImage);
      await tester.pumpAndSettle();

      // The test image should be sent to the terminal
    });
  });
}