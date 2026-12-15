import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/scroll_handler.dart';
import 'package:kterm/src/core/buffer/cell_offset.dart';
import 'package:kterm/core.dart';

/// A [TerminalMouseHandler] that always returns a fixed response, so
/// wheel events are reported as handled by the application.
class _FixedMouseHandler implements TerminalMouseHandler {
  const _FixedMouseHandler();

  @override
  String? call(TerminalMouseEvent event) => 'X';
}

void main() {
  group('TerminalScrollGestureHandler', () {
    late Terminal terminal;

    setUp(() {
      terminal = Terminal();
    });

    testWidgets(
        'Given terminal not in alt buffer, When widget built, Then renders child',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TerminalScrollGestureHandler(
            terminal: terminal,
            getCellOffset: (offset) => CellOffset(0, 0),
            getLineHeight: () => 20.0,
            simulateScroll: true,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );

      // When not in alt buffer, it should just render the child
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given simulateScroll false, When widget built, Then widget builds successfully',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TerminalScrollGestureHandler(
            terminal: terminal,
            getCellOffset: (offset) => CellOffset(0, 0),
            getLineHeight: () => 20.0,
            simulateScroll: false,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
        'Given custom getCellOffset, When widget built, Then widget builds successfully',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TerminalScrollGestureHandler(
            terminal: terminal,
            getCellOffset: (offset) => CellOffset(5, 10),
            getLineHeight: () => 20.0,
            simulateScroll: true,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );

      expect(find.byType(SizedBox), findsOneWidget);
    });
  });

  group('TerminalScrollGestureHandler alt-buffer scrolling', () {
    late Terminal terminal;

    setUp(() {
      terminal = Terminal();
    });

    Future<List<String>> pumpHandler(
      WidgetTester tester, {
      Terminal? terminalOverride,
      bool simulateScroll = true,
      CellOffset Function(Offset)? getCellOffset,
    }) async {
      final active = terminalOverride ?? terminal;
      final output = <String>[];
      active.onOutput = output.add;
      await tester.pumpWidget(
        MaterialApp(
          home: TerminalScrollGestureHandler(
            terminal: active,
            getCellOffset: getCellOffset ?? (offset) => const CellOffset(0, 0),
            getLineHeight: () => 20.0,
            simulateScroll: simulateScroll,
            child: const SizedBox(width: 100, height: 100),
          ),
        ),
      );
      await tester.pump();
      return output;
    }

    ScrollableState scrollable(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable));

    /// The scroll handler's own Listener (wheel + press). Framework widgets
    /// install their own Listeners, so match on the handler's signature.
    Finder scrollListener() => find.byWidgetPredicate(
          (w) =>
              w is Listener &&
              w.onPointerSignal != null &&
              w.onPointerDown != null,
        );

    /// The escape sequence [Terminal.keyInput] produces for [key] on an
    /// alt-buffer terminal, used to pin the simulated-scroll output.
    String expectedKeyOutput(TerminalKey key) {
      final expected = <String>[];
      final probe = Terminal(onOutput: expected.add)..useAltBuffer();
      probe.keyInput(key);
      expect(expected, hasLength(1));
      return expected.single;
    }

    testWidgets(
        'Given the terminal in alt buffer, When built, Then the scrollable '
        'listener is installed', (tester) async {
      terminal.useAltBuffer();
      await pumpHandler(tester);

      expect(scrollListener(), findsOneWidget);
      expect(find.byType(Scrollable), findsOneWidget);
    });

    testWidgets(
        'Given alt buffer, When scrolled down three lines, Then three '
        'simulated arrow-down keys are sent', (tester) async {
      terminal.useAltBuffer();
      final output = await pumpHandler(tester);

      scrollable(tester).position.jumpTo(60);
      await tester.pump();

      final expected = expectedKeyOutput(TerminalKey.arrowDown);
      expect(output, hasLength(3));
      expect(output, everyElement(expected));
    });

    testWidgets(
        'Given alt buffer, When scrolled back up three lines, Then three '
        'simulated arrow-up keys are sent', (tester) async {
      terminal.useAltBuffer();
      final output = await pumpHandler(tester);

      scrollable(tester).position.jumpTo(120);
      await tester.pump();
      // The first jump already sent 6 wheel-down events; forget them.
      output.clear();
      scrollable(tester).position.jumpTo(60);
      await tester.pump();

      final expected = expectedKeyOutput(TerminalKey.arrowUp);
      expect(output, hasLength(3));
      expect(output, everyElement(expected));
    });

    testWidgets(
        'Given a mouse handler that consumes wheel events, When scrolled, '
        'Then wheel mouse events are sent and no keys are simulated',
        (tester) async {
      terminal.useAltBuffer();
      terminal.mouseHandler = const _FixedMouseHandler();
      final output = await pumpHandler(tester);

      scrollable(tester).position.jumpTo(60);
      await tester.pump();

      expect(output, ['X', 'X', 'X']);
    });

    testWidgets(
        'Given simulateScroll disabled and no mouse handler, When scrolled, '
        'Then nothing is sent', (tester) async {
      terminal.useAltBuffer();
      final output = await pumpHandler(tester, simulateScroll: false);

      scrollable(tester).position.jumpTo(60);
      await tester.pump();

      expect(output, isEmpty);
    });

    testWidgets(
        'Given a main-buffer terminal, When it switches to alt buffer, Then '
        'the scrollable listener appears', (tester) async {
      await pumpHandler(tester);
      expect(scrollListener(), findsNothing);

      // useAltBuffer does not notify on its own; the following write does
      // (via a microtask), which drives _onTerminalUpdated -> setState.
      // pumpAndSettle lets the microtask fire and the rebuild complete.
      terminal.useAltBuffer();
      terminal.write('x');
      await tester.pumpAndSettle();

      expect(scrollListener(), findsOneWidget);
    });

    testWidgets(
        'Given the handler on one terminal, When rebuilt with an '
        'alt-buffer terminal, Then the scrollable listener appears',
        (tester) async {
      final first = Terminal();
      final second = Terminal()..useAltBuffer();

      await pumpHandler(tester, terminalOverride: first);
      expect(scrollListener(), findsNothing);

      await pumpHandler(tester, terminalOverride: second);
      expect(scrollListener(), findsOneWidget);
    });

    testWidgets(
        'Given alt buffer, When pointer signal/press events arrive, Then the '
        'scroll events use the latest pointer position', (tester) async {
      terminal.useAltBuffer();
      final positions = <Offset>[];
      await pumpHandler(
        tester,
        getCellOffset: (offset) {
          positions.add(offset);
          return const CellOffset(0, 0);
        },
      );

      // Pointer signal (wheel) at (100, 50) -> one line down.
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(100, 50),
          scrollDelta: Offset.zero,
        ),
      );
      scrollable(tester).position.jumpTo(20);
      await tester.pump();
      expect(positions, contains(const Offset(100, 50)));

      // Pointer press at (200, 100) -> two more lines down.
      final gesture = await tester.startGesture(const Offset(200, 100));
      await gesture.up();
      scrollable(tester).position.jumpTo(60);
      await tester.pump();
      expect(positions.last, const Offset(200, 100));
    });
  });
}
