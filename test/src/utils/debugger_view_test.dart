import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/utils/debugger.dart';
import 'package:kterm/src/utils/debugger_view.dart';

void main() {
  group('TerminalDebuggerView', () {
    testWidgets(
        'Given debugger view, When created with empty debugger, Then shows empty list',
        (tester) async {
      // Arrange
      final debugger = TerminalDebugger();

      // Act
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TerminalDebuggerView(debugger),
          ),
        ),
      );

      // Assert
      expect(find.byType(ListView), findsOneWidget);
    });

    testWidgets(
        'Given debugger view, When debugger has commands, Then shows commands',
        (tester) async {
      // Arrange
      final debugger = TerminalDebugger();
      debugger.write('\x1b[31m'); // SGR foreground red

      // Act
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TerminalDebuggerView(debugger),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Assert
      expect(find.byType(ListView), findsOneWidget);
    });

    testWidgets('Given debugger view, When created, Then registers listener',
        (tester) async {
      // Arrange
      final debugger = TerminalDebugger();

      // Act
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TerminalDebuggerView(debugger),
          ),
        ),
      );

      // Assert - widget should build without error
      expect(find.byType(TerminalDebuggerView), findsOneWidget);
    });

    testWidgets('Given debugger view, When disposed, Then widget is removed',
        (tester) async {
      // Arrange
      final debugger = TerminalDebugger();

      // Act - build and dispose
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TerminalDebuggerView(debugger),
          ),
        ),
      );

      expect(find.byType(TerminalDebuggerView), findsOneWidget);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(),
          ),
        ),
      );

      // Assert - widget should be removed
      expect(find.byType(TerminalDebuggerView), findsNothing);
    });

    testWidgets(
        'Given a command, When tapped, Then onSeek fires with its index and '
        'tapping again deselects', (tester) async {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[31m');
      final seeks = <int?>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TerminalDebuggerView(debugger, onSeek: seeks.add),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
      expect(seeks, [0]);

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
      expect(seeks, [0, null]);
    });

    testWidgets(
        'Given a mounted view, When the debugger gains a command, Then the '
        'view rebuilds with the new item', (tester) async {
      final debugger = TerminalDebugger();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TerminalDebuggerView(debugger)),
        ),
      );
      await tester.pumpAndSettle();

      // No commands yet.
      expect(find.byType(GestureDetector), findsNothing);

      // write() notifies listeners -> _onDebuggerChanged -> setState.
      debugger.write('\x1b[31m');
      await tester.pump();

      expect(find.byType(GestureDetector), findsOneWidget);
    });

    testWidgets(
        'Given a view on one debugger, When rebuilt with another, Then the '
        'new debugger is tracked', (tester) async {
      final first = TerminalDebugger()..write('\x1b[31m');
      final second = TerminalDebugger();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TerminalDebuggerView(first)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GestureDetector), findsOneWidget);

      // Swap to an empty debugger -> didUpdateWidget re-subscribes.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TerminalDebuggerView(second)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GestureDetector), findsNothing);

      // The new debugger is now tracked: writing rebuilds the view.
      second.write('\x1b[32m');
      await tester.pump();
      expect(find.byType(GestureDetector), findsOneWidget);
    });

    testWidgets(
        'Given the view, When a command is tapped, Then its item is marked '
        'selected', (tester) async {
      final debugger = TerminalDebugger()..write('\x1b[31m');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TerminalDebuggerView(debugger)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();

      final item = tester.widget<CommandItem>(find.byType(CommandItem).first);
      expect(item.selected, isTrue);
    });

    testWidgets(
        'Given a selected command, When tapped again, Then the item is '
        'deselected (setState runs, so the highlight repaints)',
        (tester) async {
      final debugger = TerminalDebugger()..write('\x1b[31m');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: TerminalDebuggerView(debugger)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
      expect(
        tester.widget<CommandItem>(find.byType(CommandItem).first).selected,
        isTrue,
      );

      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();

      // Before the fix this stayed selected: `selectedCommand = null` ran
      // without setState, so the view never rebuilt and _CommandItem never
      // received selected=false.
      expect(
        tester.widget<CommandItem>(find.byType(CommandItem).first).selected,
        isFalse,
      );
    });
  });
}
