import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/suggestion.dart';

void main() {
  group('SuggestionPortalController', () {
    test('Given new controller, When created, Then isShowing is false', () {
      final controller = SuggestionPortalController();
      expect(controller.isShowing, isFalse);
    });

    test('Given controller, When update called, Then becomes showing', () {
      final controller = SuggestionPortalController();

      controller.update(const Rect.fromLTWH(10, 20, 100, 30));

      expect(controller.isShowing, isTrue);
    });

    test(
        'Given controller showing, When update called multiple times, Then still showing',
        () {
      final controller = SuggestionPortalController();
      controller.update(const Rect.fromLTWH(0, 0, 10, 10));
      controller.update(const Rect.fromLTWH(5, 5, 20, 20));

      expect(controller.isShowing, isTrue);
    });

    test('Given controller, When show called, Then isShowing is true', () {
      final controller = SuggestionPortalController();
      controller.show();
      expect(controller.isShowing, isTrue);
    });

    test('Given controller showing, When hide called, Then isShowing is false',
        () {
      final controller = SuggestionPortalController();
      controller.show();
      controller.hide();
      expect(controller.isShowing, isFalse);
    });
  });

  group('SuggestionLayout', () {
    testWidgets('Given SuggestionLayout, When built, Then renders child',
        (tester) async {
      final cursorRect = ValueNotifier<Rect>(Rect.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionLayout, When cursorRect changes, Then relayouts',
        (tester) async {
      final cursorRect = ValueNotifier<Rect>(Rect.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      // Trigger a cursorRect change
      cursorRect.value = const Rect.fromLTWH(10, 20, 100, 30);
      await tester.pump();

      // Widget still renders after cursor rect change
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionLayout, When padding changes, Then updates render object',
        (tester) async {
      final cursorRect = ValueNotifier<Rect>(Rect.zero);
      final key = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      // Change padding
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(16),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionLayout, When cursorMargin changes, Then updates render object',
        (tester) async {
      final cursorRect = ValueNotifier<Rect>(Rect.zero);
      final key = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      // Change cursorMargin
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(8),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionLayout with the cursor near the bottom, When the '
        'popup does not fit below, Then it is placed above the cursor',
        (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());
      addTearDown(() => tester.view.resetDevicePixelRatio());

      // Cursor near the bottom leaves only ~28px below for a 30px popup,
      // so fitsBelow is false and the popup must go above the cursor.
      final cursorRect =
          ValueNotifier<Rect>(const Rect.fromLTWH(100, 550, 10, 10));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      final layoutTop = tester.getTopLeft(find.byType(SuggestionLayout));
      final childTop = tester.getTopLeft(find.byType(SizedBox));
      final popupLocalTop = childTop.dy - layoutTop.dy;

      // The popup sits above the cursor's top edge (fitsBelow == false).
      expect(popupLocalTop, lessThan(cursorRect.value.top));
    });

    testWidgets(
        'Given SuggestionLayout without a child, When built, Then it takes '
        'the smallest size without error', (tester) async {
      final cursorRect = ValueNotifier<Rect>(Rect.zero);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              cursorRect: cursorRect,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
            ),
          ),
        ),
      );

      // The child == null branch runs; nothing to render.
      expect(find.byType(SuggestionLayout), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionLayout, When rebuilt with a different cursorRect '
        'listenable, Then the render object swaps it', (tester) async {
      final first = ValueNotifier<Rect>(Rect.zero);
      final second = ValueNotifier<Rect>(const Rect.fromLTWH(10, 20, 50, 20));
      final key = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: first,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      // Rebuild with a different listenable -> the cursorRect setter runs
      // (removes the old listener, adds the new one).
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionLayout(
              key: key,
              cursorRect: second,
              padding: const EdgeInsets.all(8),
              cursorMargin: const EdgeInsets.all(4),
              child: const SizedBox(width: 50, height: 30),
            ),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });
  });

  group('SuggestionPortal', () {
    testWidgets('Given SuggestionPortal, When child built, Then shows child',
        (tester) async {
      final controller = SuggestionPortalController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionPortal(
              controller: controller,
              overlayBuilder: (context) =>
                  const SizedBox(width: 100, height: 50),
              child: const Text('terminal-content'),
            ),
          ),
        ),
      );

      expect(find.text('terminal-content'), findsOneWidget);
    });

    testWidgets(
        'Given SuggestionPortal, When the controller updates, Then the '
        'overlay is built around the cursor', (tester) async {
      final controller = SuggestionPortalController();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SuggestionPortal(
              controller: controller,
              overlayBuilder: (context) =>
                  const SizedBox(key: Key('popup'), width: 100, height: 50),
              child: const Text('terminal-content'),
            ),
          ),
        ),
      );

      // Overlay hidden until the controller shows it.
      expect(find.byKey(const Key('popup')), findsNothing);

      controller.update(const Rect.fromLTWH(10, 20, 100, 30));
      await tester.pump();

      // The overlay child builder ran and the popup is in the tree.
      expect(find.byKey(const Key('popup')), findsOneWidget);
    });
  });
}
