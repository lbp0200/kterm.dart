import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/kterm.dart';

/// Tests for how [TerminalView] routes multi-character inserts coming out of
/// the IME text input system: an IME composition commit must be delivered as
/// ordinary typing, while a clipboard paste that did not go through the
/// shortcut path (mobile long-press, shortcut-less platforms) must still be
/// announced with bracketed paste markers.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<Terminal> pumpTerminalView(
    WidgetTester tester,
    List<String> terminalOutput, {
    TerminalController? controller,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    addTearDown(() => tester.view.resetPhysicalSize());
    addTearDown(() => tester.view.resetDevicePixelRatio());

    final terminal = Terminal(onOutput: terminalOutput.add);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TerminalView(terminal, controller: controller),
      ),
    ));

    // Focus the view so the IME text input connection is opened.
    // https://github.com/flutter/flutter/issues/11181#issuecomment-314936646
    await tester.tap(find.byType(TerminalView));
    await tester.pump(Duration(seconds: 1));

    return terminal;
  }

  group('TerminalView IME input', () {
    testWidgets(
        'Given bracketed paste mode on, When an IME composition commits, Then the committed text is sent without paste markers',
        (tester) async {
      final terminalOutput = <String>[];
      final terminal = await pumpTerminalView(tester, terminalOutput);

      terminal.write('\x1b[?2004h'); // bracketed paste mode on
      terminalOutput.clear();

      // Pinyin composing: the raw text sits in the field under a composing
      // range.
      binding.testTextInput.updateEditingValue(const TextEditingValue(
        text: '你好',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      ));
      await binding.idle();

      // Candidate selected: composing collapses and the commit arrives.
      binding.testTextInput.updateEditingValue(const TextEditingValue(
        text: '你好',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange.empty,
      ));
      await binding.idle();

      final output = terminalOutput.join();
      expect(output, equals('你好'));
      expect(output, isNot(contains('\x1b[200~')));
      expect(output, isNot(contains('\x1b[201~')));
    });

    testWidgets(
        'Given bracketed paste mode on, When multi-character text is inserted without composing, Then it is sent as a bracketed paste',
        (tester) async {
      final terminalOutput = <String>[];
      final terminal = await pumpTerminalView(tester, terminalOutput);

      terminal.write('\x1b[?2004h');
      terminalOutput.clear();

      // What the mobile long-press "Paste" gesture produces: no composing
      // ever happened.
      binding.testTextInput.enterText('ls -al');
      await binding.idle();

      final output = terminalOutput.join();
      expect(output, startsWith('\x1b[200~'));
      expect(output, endsWith('\x1b[201~'));
      expect(output, contains('ls -al'));
    });

    testWidgets(
        'Given a shortcut paste already sent, When the IME duplicate insert arrives, Then it is dropped',
        (tester) async {
      final terminalOutput = <String>[];
      final controller = TerminalController();
      final terminal = await pumpTerminalView(tester, terminalOutput,
          controller: controller);
      controller.markPasteFromShortcut();

      // The shortcut path (Cmd+V) already ran terminal.paste().
      terminal.paste('git status');
      terminalOutput.clear();

      binding.testTextInput.enterText('git status');
      await binding.idle();

      expect(terminalOutput, isEmpty);

      // Let the 200ms dedup window expire so no timer outlives the test.
      await tester.pump(const Duration(milliseconds: 250));
    });

    testWidgets(
        'Given an IME commit that somehow contains an escape sequence, Then the sequence is stripped but the text is sent',
        (tester) async {
      final terminalOutput = <String>[];
      await pumpTerminalView(tester, terminalOutput);

      binding.testTextInput.updateEditingValue(const TextEditingValue(
        text: 'a\u001b[31mb',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ));
      await binding.idle();

      binding.testTextInput.updateEditingValue(const TextEditingValue(
        text: 'a\u001b[31mb',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange.empty,
      ));
      await binding.idle();

      final output = terminalOutput.join();
      expect(output, equals('ab'));
    });

    testWidgets(
        'Given no composing and paste mode off, When text is typed into the field, Then it is sent as plain input',
        (tester) async {
      final terminalOutput = <String>[];
      await pumpTerminalView(tester, terminalOutput);

      binding.testTextInput.enterText('ls');
      await binding.idle();

      expect(terminalOutput.join(), equals('ls'));
    });
  });
}
