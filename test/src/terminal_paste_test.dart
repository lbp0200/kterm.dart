import 'package:test/test.dart';
import 'package:kterm/core.dart';

void main() {
  group('Terminal.paste', () {
    test('Given plain text, When paste called, Then keeps text unchanged', () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      terminal.paste('hello world');

      expect(terminalOutput.join(), equals('hello world'));
    });

    test(
        'Given text with ANSI escape sequences, When paste called, Then filters out escape sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Text with ANSI color codes
      terminal.paste('\x1b[31mred text\x1b[0m');

      // Escape sequences should be filtered, leaving only the visible text
      expect(terminalOutput.join(), equals('red text'));
    });

    test(
        'Given text with multiple ANSI escape sequences, When paste called, Then filters all escape sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Text with multiple ANSI codes (bold, color, underline)
      terminal.paste('\x1b[1m\x1b[31m\x1b[4mstyled\x1b[0m');

      expect(terminalOutput.join(), equals('styled'));
    });

    test(
        'Given text with cursor movement sequences, When paste called, Then filters sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Text with cursor movement
      terminal.paste('line1\x1b[2Jline2\x1b[1Gtext');

      // All escape sequences filtered
      expect(terminalOutput.join(), equals('line1line2text'));
    });

    test('Given empty text, When paste called, Then outputs empty string', () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      terminal.paste('');

      expect(terminalOutput.join(), isEmpty);
    });

    test(
        'Given text with colon-style escape sequences, When paste called, Then filters them as well',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Colons are valid CSI parameter bytes (ECMA-48 0x30-0x3F), so `4:5` is
      // one sequence and must not leak through as text.
      terminal.paste('\x1b[0m\x1b[4:5m');

      expect(terminalOutput.join(), isEmpty);
    });

    test(
        'Given bracketed paste mode enabled, When paste called, Then wraps text with paste markers',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Enable bracketed paste mode
      terminal.write('\x1b[?2004h');

      terminal.paste('test');

      final output = terminalOutput.join();
      // Should start with \x1b[200~ and end with \x1b[201~
      expect(output, startsWith('\x1b[200~'));
      expect(output, endsWith('\x1b[201~'));
      expect(output, contains('test'));
    });

    test(
        'Given bracketed paste mode disabled, When paste called, Then does not wrap with markers',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Ensure bracketed paste mode is disabled (default)
      terminal.write('\x1b[?2004l');

      terminal.paste('test');

      expect(terminalOutput.join(), equals('test'));
    });

    test(
        'Given text with mixed content and escape sequences, When paste called, Then filters escape sequences and keeps text',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Mixed content: regular text + ANSI codes + regular text
      terminal.paste('Hello \x1b[1;31mWorld\x1b[0m!');

      expect(terminalOutput.join(), equals('Hello World!'));
    });

    test(
        'Given text with 256-color escape codes, When paste called, Then filters sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // 256-color code
      terminal.paste('\x1b[38;5;196mred\x1b[0m');

      expect(terminalOutput.join(), equals('red'));
    });

    test(
        'Given text with RGB escape codes, When paste called, Then filters sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // RGB color code
      terminal.paste('\x1b[38;2;255;0;0mred\x1b[0m');

      expect(terminalOutput.join(), equals('red'));
    });

    test(
        'Given text with OSC escape codes, When paste called, Then filters OSC sequences',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // OSC (Operating System Command) - often used for window titles
      terminal.paste('\x1b]0;title\x1b\\text');

      expect(terminalOutput.join(), equals('text'));
    });

    // A paste that leaks part of a sequence is worse than one that leaks all of
    // it: dropping the BEL terminator of an OSC while keeping its header leaves
    // the string open, and the remote program then swallows whatever the user
    // types next.
    test(
        'Given an OSC 8 hyperlink terminated by BEL, When paste called, Then keeps the text and drops the whole sequence',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      terminal.paste('link\x1b]8;;http://example.com\x07tail');

      expect(terminalOutput.join(), equals('linktail'));
    });

    test(
        'Given an unterminated OSC, When paste called, Then drops the string without eating the newline after it',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      terminal.paste('echo hi\x1b]8;;http://example.com\nworld');

      expect(terminalOutput.join(), equals('echo hi\rworld'));
    });

    test(
        'Given a paste containing escape sequences, When paste called, Then no escape byte reaches the program',
        () {
      const inputs = [
        'hide\x1b[?25l', // DECSET: cursor would disappear
        'show\x1b[?25h',
        'alt\x1b[?1049h', // alt screen: the prompt would vanish
        'ss3\x1bOP', // SS3: the program reads it as F1
        'charset\x1b(B', // single-shift charset selection
        'del\x1b[3~',
        'move\x1b[2;10H', // cursor addressing
        'erase\x1b[2J',
        'kitty\x1b[13;2u', // Kitty CSI u
        'dcs\x1bP1\$qyy\x1b\\', // DCS string
        'a\x1bb', // lone ESC between letters
        'a\x1b', // trailing lone ESC
        'a\x1b[?1049', // CSI with no final byte
        'a\x1b[4:5m', // colon-style CSI parameter
        'a\x1b7b', // save cursor
      ];

      for (final input in inputs) {
        final terminalOutput = <String>[];
        final terminal = Terminal(onOutput: terminalOutput.add);

        terminal.paste(input);

        final output = terminalOutput.join();
        expect(output, isNot(contains('\x1b')), reason: 'leaked: ' + input);
      }
    });

    test(
        'Given bracketed paste mode enabled, When paste called with escape sequences, Then the bracketed payload carries none',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      terminal.write('\x1b[?2004h');
      terminal.paste('a\x1b[?25lb\x1b]0;t\x07c');

      expect(
        terminalOutput.join(),
        equals('\x1b[200~abc\x1b[201~'),
      );
    });

    test(
        'Given text with control characters, When paste called, Then filters control characters except TAB/LF/CR',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // Control characters: BEL (\x07), FF (\x0c), SO (\x0e), SI (\x0f)
      terminal.paste('hello\x07world\x0ctest\x0eabc\x0fdef');

      // All control characters should be filtered, only visible text remains
      expect(terminalOutput.join(), equals('helloworldtestabcdef'));
    });

    test(
        'Given text with TAB/LF/CR, When paste called, Then keeps TAB and CR, normalizes LF to CR',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // TAB (\x09) and CR (\x0d) are preserved, LF (\x0a) is normalized to CR
      terminal.paste('line1\x09col2\x0aline2\x0dcarriage');

      expect(terminalOutput.join(), equals('line1\tcol2\rline2\rcarriage'));
    });

    test(
        'Given text with mixed escape sequences and control characters, When paste called, Then filters both',
        () {
      final terminalOutput = <String>[];
      final terminal = Terminal(onOutput: terminalOutput.add);

      // ANSI color + control char + ANSI cursor movement + text
      terminal.paste('\x1b[31mred\x07text\x1b[0m\x0c normal');

      // Both ANSI sequences and control chars filtered, only visible text remains
      expect(terminalOutput.join(), equals('redtext normal'));
    });
  });
}
