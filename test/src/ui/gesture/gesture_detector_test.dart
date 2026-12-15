import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/gesture/gesture_detector.dart';

void main() {
  group('TerminalGestureDetector', () {
    testWidgets('builds with child widget', (tester) async {
      await tester.pumpWidget(
        const TerminalGestureDetector(
          child: SizedBox(width: 100, height: 100),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets('accepts tap callbacks', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onTapDown: (_) {},
          onTapUp: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      // Widget should build without error
      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts single tap callback', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onSingleTapUp: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts double tap callback', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onDoubleTapDown: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts secondary tap callbacks', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onSecondaryTapDown: (_) {},
          onSecondaryTapUp: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts tertiary tap callbacks', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onTertiaryTapDown: (_) {},
          onTertiaryTapUp: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts long press callbacks', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onLongPressStart: (_) {},
          onLongPressMoveUpdate: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts drag callbacks', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onDragStart: (_) {},
          onDragUpdate: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('accepts all gesture callbacks simultaneously', (tester) async {
      await tester.pumpWidget(
        TerminalGestureDetector(
          onTapDown: (_) {},
          onTapUp: (_) {},
          onSingleTapUp: (_) {},
          onDoubleTapDown: (_) {},
          onSecondaryTapDown: (_) {},
          onSecondaryTapUp: (_) {},
          onTertiaryTapDown: (_) {},
          onTertiaryTapUp: (_) {},
          onLongPressStart: (_) {},
          onLongPressMoveUpdate: (_) {},
          onDragStart: (_) {},
          onDragUpdate: (_) {},
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    testWidgets('widget tree contains RawGestureDetector with child',
        (tester) async {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: TerminalGestureDetector(
            child: Text('Test'),
          ),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
    });

    testWidgets('works without any callbacks', (tester) async {
      await tester.pumpWidget(
        const TerminalGestureDetector(
          child: SizedBox(width: 100, height: 100),
        ),
      );

      expect(find.byType(RawGestureDetector), findsOneWidget);
    });

    group('gesture firing', () {
      testWidgets('single tap fires tapDown, tapUp and singleTapUp once',
          (tester) async {
        var tapDowns = 0;
        var tapUps = 0;
        var singleTapUps = 0;
        var doubleTapDowns = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onTapDown: (_) => tapDowns++,
          onTapUp: (_) => tapUps++,
          onSingleTapUp: (_) => singleTapUps++,
          onDoubleTapDown: (_) => doubleTapDowns++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox));
        await tester.pump(const Duration(milliseconds: 350));

        expect(tapDowns, 1);
        expect(tapUps, 1);
        expect(singleTapUps, 1);
        expect(doubleTapDowns, 0);
      });

      testWidgets(
          'double tap fires tapUp for both taps but singleTapUp only once',
          (tester) async {
        var tapDowns = 0;
        var tapUps = 0;
        var singleTapUps = 0;
        var doubleTapDowns = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onTapDown: (_) => tapDowns++,
          onTapUp: (_) => tapUps++,
          onSingleTapUp: (_) => singleTapUps++,
          onDoubleTapDown: (_) => doubleTapDowns++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        final target = find.byType(SizedBox);
        await tester.tap(target);
        await tester.tap(target);
        await tester.pump(const Duration(milliseconds: 350));

        expect(tapDowns, 2);
        // Regression: onTapUp used to be swallowed by _handleTapUp.
        expect(tapUps, 2);
        expect(singleTapUps, 1);
        expect(doubleTapDowns, 1);
      });

      testWidgets('secondary tap fires secondary callbacks', (tester) async {
        var downs = 0;
        var ups = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onSecondaryTapDown: (_) => downs++,
          onSecondaryTapUp: (_) => ups++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox), buttons: kSecondaryButton);
        await tester.pump(const Duration(milliseconds: 350));

        expect(downs, 1);
        expect(ups, 1);
      });

      testWidgets('tertiary tap fires tertiary callbacks', (tester) async {
        var downs = 0;
        var ups = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onTertiaryTapDown: (_) => downs++,
          onTertiaryTapUp: (_) => ups++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        await tester.tap(find.byType(SizedBox), buttons: kTertiaryButton);
        await tester.pump(const Duration(milliseconds: 350));

        expect(downs, 1);
        expect(ups, 1);
      });

      testWidgets('long press fires start and move updates', (tester) async {
        var starts = 0;
        var moveUpdates = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onLongPressStart: (_) => starts++,
          onLongPressMoveUpdate: (_) => moveUpdates++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        final gesture =
            await tester.startGesture(tester.getCenter(find.byType(SizedBox)));
        await tester.pump(const Duration(milliseconds: 600));
        await gesture.moveBy(const Offset(10, 10));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(starts, 1);
        expect(moveUpdates, 1);
      });

      testWidgets('mouse drag fires drag start and update', (tester) async {
        var starts = 0;
        var updates = 0;
        await tester.pumpWidget(TerminalGestureDetector(
          onDragStart: (_) => starts++,
          onDragUpdate: (_) => updates++,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(width: 100, height: 100, child: Text('t')),
          ),
        ));

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(SizedBox)),
          kind: PointerDeviceKind.mouse,
          buttons: kPrimaryButton,
        );
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump();
        await gesture.up();
        await tester.pump();

        expect(starts, 1);
        expect(updates, 1);
      });
    });
  });
}
