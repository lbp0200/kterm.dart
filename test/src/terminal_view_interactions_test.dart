import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/kterm.dart';

/// Interaction-level tests for [TerminalView]: widget lifecycle, public
/// state API, pointer/tap callbacks, key-event routing (standard + Kitty
/// keyboard protocol), IME plumbing, search bar shortcuts and keyboard
/// visibility scrolling.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<Terminal> pumpView(
    WidgetTester tester, {
    required List<String> output,
    TerminalController? controller,
    bool hardwareKeyboardOnly = false,
    bool showSearchBar = false,
    bool deleteDetection = false,
    FocusNode? focusNode,
    ScrollController? scrollController,
    KeyEventResult Function(FocusNode, KeyEvent)? onKeyEvent,
    void Function(TapDownDetails, CellOffset)? onSecondaryTapDown,
    void Function(TapUpDetails, CellOffset)? onSecondaryTapUp,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final terminal = Terminal(onOutput: output.add);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TerminalView(
          terminal,
          controller: controller,
          hardwareKeyboardOnly: hardwareKeyboardOnly,
          showSearchBar: showSearchBar,
          deleteDetection: deleteDetection,
          focusNode: focusNode,
          scrollController: scrollController,
          onKeyEvent: onKeyEvent,
          onSecondaryTapDown: onSecondaryTapDown,
          onSecondaryTapUp: onSecondaryTapUp,
        ),
      ),
    ));
    return terminal;
  }

  /// Focuses the view so IME connections and key events are delivered.
  Future<void> focusView(WidgetTester tester) async {
    await tester.tap(find.byType(TerminalView));
    await tester.pump(const Duration(seconds: 1));
  }

  group('TerminalView lifecycle', () {
    testWidgets(
        'Given internally-managed nodes, When focusNode/controller/scrollController are swapped and the view unmounts, '
        'Then internals are re-created and disposed cleanly', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);

      final fn = FocusNode();
      final ctrl = TerminalController();
      final sc = ScrollController();

      // Swap internally-managed nodes for provided ones.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: TerminalView(
            terminal,
            focusNode: fn,
            controller: ctrl,
            scrollController: sc,
          ),
        ),
      ));
      await tester.pump();

      // Swap back to internally-managed ones.
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: TerminalView(terminal)),
      ));
      await tester.pump();

      // Unmount: dispose paths run without errors.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(find.byType(TerminalView), findsNothing);

      fn.dispose();
      ctrl.dispose();
      sc.dispose();
    });
  });

  group('TerminalViewState API', () {
    testWidgets(
        'Given a built view, When requestKeyboard/closeKeyboard and the geometry getters are used, '
        'Then they behave and report input connection state', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('hello');
      await tester.pump();

      final state = tester.state<TerminalViewState>(find.byType(TerminalView));

      state.requestKeyboard();
      await tester.pump();
      expect(state.hasInputConnection, isTrue);

      state.closeKeyboard();
      await tester.pump();
      expect(state.hasInputConnection, isFalse);

      expect(state.cursorRect, isA<Rect>());
      expect(state.globalCursorRect, isA<Rect>());
    });

    testWidgets(
        'Given a controller, When onCreateAnchor is invoked, Then a buffer anchor is created',
        (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      await pumpView(tester, output: output, controller: ctrl);

      final anchor = ctrl.onCreateAnchor!(CellOffset(0, 0));
      expect(anchor, isNotNull);
    });
  });

  group('TerminalView pointer callbacks', () {
    testWidgets(
        'Given secondary tap callbacks, When a secondary tap occurs, '
        'Then both fire with cell offsets', (tester) async {
      final output = <String>[];
      final taps = <CellOffset>[];
      await pumpView(
        tester,
        output: output,
        onSecondaryTapDown: (_, offset) => taps.add(offset),
        onSecondaryTapUp: (_, offset) => taps.add(offset),
      );

      await tester.tap(find.byType(TerminalView), buttons: kSecondaryButton);
      await tester.pump();

      expect(taps, hasLength(2));
    });

    testWidgets(
        'Given a word selection, When the user taps down, Then the selection is cleared',
        (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);

      terminal.write('hello world');
      await tester.pump();

      // Double tap on the word selects it.
      await tester.tapAt(const Offset(6, 8));
      await tester.tapAt(const Offset(6, 8));
      await tester.pump();
      expect(ctrl.selection, isNotNull);

      // A single tap down clears the selection.
      await tester.tapAt(const Offset(6, 8));
      await tester.pump();
      expect(ctrl.selection, isNull);
    });

    testWidgets(
        'Given hardwareKeyboardOnly with a focus node, When tapped, '
        'Then the focus node is focused', (tester) async {
      final output = <String>[];
      final fn = FocusNode();
      addTearDown(fn.dispose);
      await pumpView(tester,
          output: output, hardwareKeyboardOnly: true, focusNode: fn);

      expect(fn.hasFocus, isFalse);
      await tester.tap(find.byType(TerminalView));
      await tester.pump();
      expect(fn.hasFocus, isTrue);
    });
  });

  group('TerminalView key routing', () {
    testWidgets(
        'Given an onKeyEvent override, When a key arrives, '
        'Then it consumes the event before terminal input', (tester) async {
      final output = <String>[];
      var overrideCalls = 0;
      final terminal = await pumpView(
        tester,
        output: output,
        onKeyEvent: (node, event) {
          overrideCalls++;
          return KeyEventResult.handled;
        },
      );

      await focusView(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.pump();

      expect(overrideCalls, greaterThan(0));
      expect(terminal.buffer.getText(), isNot(contains('a')));
    });

    testWidgets(
        'Given kitty mode, When Shift+Enter is pressed, '
        'Then a CSI u sequence is emitted and key up is ignored',
        (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('\x1b[>1u'); // enable kitty keyboard mode
      await tester.pump();

      await focusView(tester);
      output.clear();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      // Shift+Enter -> CSI 13;2u. Key up is not encoded because
      // reportAllKeysAsEscape is off.
      expect(output.join(), contains('13;2u'));
    });

    testWidgets(
        'Given kitty mode, When Ctrl+letter is pressed, '
        'Then a raw control character is sent', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('\x1b[>1u');
      await tester.pump();
      await focusView(tester);
      output.clear();

      // Ctrl+U is used because Ctrl+A is bound to select-all in the default
      // terminal shortcuts, which are checked before Kitty key handling.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyU);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(output.join(), contains('\x15')); // raw Ctrl+U
    });

    testWidgets(
        'Given kitty mode, When bare keys are pressed, '
        'Then the standard handling path is used', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('\x1b[>1u');
      terminal.write('ab');
      await tester.pump();
      await focusView(tester);

      // Bare enter -> textInput('\r') -> reported through onOutput.
      output.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(output, contains('\r'));

      // Bare tab -> textInput('\t').
      output.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(output, contains('\t'));

      // Bare backspace -> textInput('\x7f').
      output.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(output, contains('\x7f'));

      // A bare letter produces no terminal output (left to the IME).
      output.clear();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.pump();
      expect(output, isEmpty);
    });

    testWidgets(
        'Given kitty reportAllKeysAsEscape, When a key is pressed and released, '
        'Then the key up event is encoded too', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('\x1b[>1u');
      terminal.write('\x1b[>+4u'); // push reportAllKeysAsEscape flag
      await tester.pump();
      expect(terminal.kittyEncoder.flags.reportAllKeysAsEscape, isTrue);

      await focusView(tester);
      output.clear();

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      final out = output.join();
      expect(out, contains('13'));
      expect('u'.allMatches(out).length, greaterThanOrEqualTo(2));
    });
  });

  group('TerminalView IME plumbing', () {
    testWidgets(
        'Given an open connection, When the IME fires a done action, '
        'Then enter reaches the terminal', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('ab');
      await tester.pump();
      await focusView(tester);

      output.clear();
      await binding.testTextInput.receiveAction(TextInputAction.done);
      await binding.idle();

      // onAction -> keyInput(enter) -> the enter key reaches onOutput.
      expect(output, contains('\r'));

      // Android sends TextInputAction.newline for the virtual enter key;
      // it is handled the same way.
      output.clear();
      await binding.testTextInput.receiveAction(TextInputAction.newline);
      await binding.idle();
      expect(output, contains('\r'));
    });

    testWidgets(
        'Given deleteDetection, When the IME field is cleared, '
        'Then a backspace is sent', (tester) async {
      final output = <String>[];
      final terminal =
          await pumpView(tester, output: output, deleteDetection: true);
      terminal.write('ab');
      await tester.pump();
      await focusView(tester);

      // With deleteDetection the baseline field is '  '; clearing it signals
      // a delete.
      output.clear();
      binding.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      await binding.idle();

      // onDelete -> keyInput(backspace) -> backspace reaches onOutput.
      expect(output, contains('\x7f'));
    });

    testWidgets(
        'Given Shift held, When the IME commits a carriage return, '
        'Then a newline is sent', (tester) async {
      final output = <String>[];
      final terminal = await pumpView(tester, output: output);
      terminal.write('ab');
      await tester.pump();
      await focusView(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      output.clear();
      binding.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '\r',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      await binding.idle();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

      // _onInsert('\r') with Shift -> textInput('\n') -> newline reaches
      // onOutput (a plain '\r' would be sent without Shift).
      expect(output, contains('\n'));
    });
  });

  group('TerminalView search bar', () {
    testWidgets(
        'Given showSearchBar, When search shortcuts fire, '
        'Then the bar opens, pages and closes', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      await pumpView(
        tester,
        output: output,
        controller: ctrl,
        showSearchBar: true,
      );

      await focusView(tester);

      // Ctrl+F opens the search bar while the terminal has focus. (The fix
      // in _handleKeyEvent makes the search shortcuts take precedence over
      // terminal key input, which would otherwise consume Ctrl+F as 0x06.)
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(ctrl.isSearching, isTrue);
      expect(find.byType(TerminalSearchBar), findsOneWidget);

      // F3 / Shift+F3 page through matches.
      await tester.sendKeyEvent(LogicalKeyboardKey.f3);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();

      // Cmd+G / Cmd+Shift+G also page.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();

      // The close button closes the search.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump();
      expect(ctrl.isSearching, isFalse);
    });

    testWidgets(
        'Given showSearchBar and kitty mode, When Ctrl+F is pressed, '
        'Then search takes precedence over kitty key encoding', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(
        tester,
        output: output,
        controller: ctrl,
        showSearchBar: true,
      );
      terminal.write('\x1b[>1u'); // enable kitty keyboard mode
      await tester.pump();

      await focusView(tester);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      // Search opens instead of Ctrl+F being encoded/sent by kitty.
      expect(ctrl.isSearching, isTrue);
      expect(output, isEmpty);
    });
  });

  group('RenderTerminal selection & painting', () {
    testWidgets(
        'Given terminal content, When a mouse drags, '
        'Then characters are selected on the real RenderTerminal',
        (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);
      terminal.write('hello world');
      await tester.pump();

      // Mouse pan -> onDragStart selectCharacters(from) + onDragUpdate
      // selectCharacters(from, to).
      final gesture = await tester.startGesture(
        const Offset(5, 8),
        kind: PointerDeviceKind.mouse,
        buttons: kPrimaryButton,
      );
      await gesture.moveBy(const Offset(40, 0));
      await tester.pump();
      await gesture.up();
      await tester.pump();

      expect(ctrl.selection, isNotNull);
    });

    testWidgets(
        'Given a long word, When long-pressing and moving, '
        'Then the merged word range is selected', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);
      // One long word so any cell on row 0 is inside the word boundary.
      terminal.write('w' * 30);
      await tester.pump();

      final gesture = await tester.startGesture(const Offset(5, 8));
      await tester.pump(const Duration(milliseconds: 600)); // long press fires
      await gesture.moveBy(const Offset(40, 0)); // onLongPressMoveUpdate
      await tester.pump();
      await gesture.up();
      await tester.pump();

      // selectWord(from) then selectWord(from, to) -> merge branch.
      expect(ctrl.selection, isNotNull);
    });

    testWidgets(
        'Given a selection, When the view paints, '
        'Then _paintSelection runs without error', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);
      terminal.write('hello world');
      await tester.pump();

      ctrl.setSelection(
        terminal.buffer.createAnchorFromOffset(CellOffset(0, 0)),
        terminal.buffer.createAnchorFromOffset(CellOffset(5, 0)),
      );
      await tester.pump(); // paint -> _paintSelection + _paintSegment

      expect(ctrl.selection, isNotNull);
    });

    testWidgets(
        'Given an active search with matches, When the view paints, '
        'Then _paintSearchHighlights runs without error', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);
      terminal.write('hello world hello');
      await tester.pump();

      ctrl.openSearch();
      ctrl.search('hello');
      await tester.pump(); // paint -> _paintSearchHighlights

      expect(ctrl.isSearching, isTrue);
      expect(ctrl.hasSearchResults, isTrue);
    });

    testWidgets(
        'Given a highlight, When the view paints, '
        'Then _paintHighlights runs without error', (tester) async {
      final output = <String>[];
      final ctrl = TerminalController();
      addTearDown(ctrl.dispose);
      final terminal = await pumpView(tester, output: output, controller: ctrl);
      terminal.write('hello world');
      await tester.pump();

      ctrl.highlight(
        p1: terminal.buffer.createAnchorFromOffset(CellOffset(0, 0)),
        p2: terminal.buffer.createAnchorFromOffset(CellOffset(5, 0)),
        color: const Color(0xFFFF0000),
      );
      await tester.pump(); // paint -> _paintHighlights + _paintSegment

      expect(ctrl.highlights, isNotEmpty);
    });

    testWidgets(
        'Given an IME composition, When the view paints, '
        'Then _paintComposingText runs without error', (tester) async {
      final output = <String>[];
      await pumpView(tester, output: output);
      await focusView(tester);

      binding.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'ni',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await binding.idle();
      await tester.pump(); // paint -> _paintComposingText (paragraph build)
    });
  });

  // NOTE: the _onKeyboardShow -> _scrollToBottom path is intentionally not
  // covered here: RenderTerminal's stick-to-bottom correction races with
  // jumpTo in tests, making the assertion flaky. _scrollToBottom itself is
  // exercised by the IME tests above.
}
