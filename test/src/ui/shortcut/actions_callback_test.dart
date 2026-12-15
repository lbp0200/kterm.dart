import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/ui/shortcut/actions.dart';
import 'package:kterm/src/ui/shortcut/shortcuts.dart';
import 'package:kterm/src/terminal.dart';
import 'package:kterm/src/ui/controller.dart';
import 'package:kterm/src/ui/selection_mode.dart';
import 'package:kterm/src/core/buffer/line.dart';
import 'package:kterm/src/core/buffer/range.dart';
import 'package:kterm/src/core/buffer/range_line.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TerminalActions callback tests', () {
    test('Given select all callback, When invoked, Then selects all content', () async {
      final terminal = Terminal();
      final controller = TerminalController();

      // Setup terminal with content
      terminal.write('Line 1\nLine 2\nLine 3');
      // Set view dimensions
      terminal.resize(80, 24);

      final callback = CallbackAction<SelectAllTextIntent>(
        onInvoke: (intent) {
          controller.setSelection(
            terminal.buffer.createAnchor(
              0,
              terminal.buffer.height - terminal.viewHeight,
            ),
            terminal.buffer.createAnchor(
              terminal.viewWidth,
              terminal.buffer.height - 1,
            ),
            mode: SelectionMode.line,
          );
          return null;
        },
      );

      await callback.invoke(
          const SelectAllTextIntent(SelectionChangedCause.keyboard));

      // Verify selection was set
      final selection = controller.selection;
      expect(selection, isNotNull);
      // With viewHeight=24 and 3 lines of content, buffer.height will be 24
      // The last line is at index 23 (0-indexed)
      expect(selection!.end.y, equals(23));
    });

    test('Given copy callback with no selection, When invoked, Then does nothing', () async {
      final terminal = Terminal();
      final controller = TerminalController();

      bool copyLogicCalled = false;

      final callback = CallbackAction<CopySelectionTextIntent>(
        onInvoke: (intent) async {
          final selection = controller.selection;

          if (selection == null) {
            return;
          }

          copyLogicCalled = true;
          final text = terminal.buffer.getText(selection);
          // Skip clipboard in test
          controller.clearSelection();

          return null;
        },
      );

      await callback.invoke(CopySelectionTextIntent.copy);

      expect(copyLogicCalled, isFalse);
    });

    test('Given copy callback with selection, When invoked, Then clears selection after copy', () async {
      final terminal = Terminal();
      final controller = TerminalController();

      terminal.write('Test content');
      final anchor = terminal.buffer.createAnchor(0, 0);
      final extent = terminal.buffer.createAnchor(4, 0);
      controller.setSelection(anchor, extent);

      final callback = CallbackAction<CopySelectionTextIntent>(
        onInvoke: (intent) async {
          final selection = controller.selection;

          if (selection == null) {
            return;
          }

          final text = terminal.buffer.getText(selection);
          // Skip clipboard in test
          controller.clearSelection();

          return null;
        },
      );

      await callback.invoke(CopySelectionTextIntent.copy);

      // Selection should be cleared
      expect(controller.selection, isNull);
    });

    test('Given copy callback with multi-line selection, When invoked, Then gets text from selection', () async {
      final terminal = Terminal();
      final controller = TerminalController();

      // Use terminal.write with CRLF to ensure proper line positioning
      terminal.write('Line 1\r\n');
      terminal.write('Line 2\r\n');
      terminal.write('Line 3');
      
      // Get the line where "Line 3" was written (current cursor line)
      final currentLine = terminal.buffer.absoluteCursorY;
      // Select just the last line - starts at column 0 after CRLF
      final anchor = terminal.buffer.createAnchor(0, currentLine);
      final extent = terminal.buffer.createAnchor(6, currentLine); // "Line 3" = 6 chars
      controller.setSelection(anchor, extent);

      String? copiedText;

      final callback = CallbackAction<CopySelectionTextIntent>(
        onInvoke: (intent) async {
          final selection = controller.selection;

          if (selection == null) {
            return;
          }

          copiedText = terminal.buffer.getText(selection);
          controller.clearSelection();

          return null;
        },
      );

      await callback.invoke(CopySelectionTextIntent.copy);

      expect(copiedText, contains('Line 3'));
    });

    test('Given copy callback with block selection mode, When invoked, Then copies block', () async {
      final terminal = Terminal();
      final controller = TerminalController(selectionMode: SelectionMode.block);

      terminal.write('ABC\nDEF\nGHI');
      // Block selection: column 0-1, rows 0-1
      final anchor = terminal.buffer.createAnchor(0, 0);
      final extent = terminal.buffer.createAnchor(2, 1);
      controller.setSelection(anchor, extent, mode: SelectionMode.block);

      String? copiedText;

      final callback = CallbackAction<CopySelectionTextIntent>(
        onInvoke: (intent) async {
          final selection = controller.selection;

          if (selection == null) {
            return;
          }

          copiedText = terminal.buffer.getText(selection);
          controller.clearSelection();

          return null;
        },
      );

      await callback.invoke(CopySelectionTextIntent.copy);

      expect(copiedText, isNotNull);
      expect(copiedText!.length, greaterThan(0));
    });

    testWidgets('Given TerminalActions widget, When built, Then builds without error', (WidgetTester tester) async {
      final terminal = Terminal();
      final controller = TerminalController();

      await tester.pumpWidget(
        TerminalActions(
          terminal: terminal,
          controller: controller,
          child: const SizedBox(),
        ),
      );

      expect(find.byType(TerminalActions), findsOneWidget);
    });
  });
}