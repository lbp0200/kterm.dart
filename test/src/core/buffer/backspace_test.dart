import 'package:test/test.dart';
import 'package:kterm/core.dart';

/// Backspace (`BS`, `\x08`) cursor semantics.
///
/// Programs that do their own line editing — bash/zsh's readline, nano, less —
/// move the cursor locally with plain `\b` and expect the terminal to agree
/// with their own model. When BS clamps at column 0, or rests on the filler
/// half of a wide character, the local cursor stops matching the remote one and
/// the redraw lands on the wrong cell: the classic "cursor jumps around" bug
/// when editing a long pasted command.
void main() {
  Terminal newTerminal(int cols, int rows, {List<String>? output}) {
    final terminal = Terminal(onOutput: output?.add);
    terminal.resize(cols, rows);
    return terminal;
  }

  String cpr(Terminal terminal) {
    final output = <String>[];
    terminal.onOutput = output.add;
    terminal.write('\x1b[6n');
    return output.join();
  }

  group('Backspace', () {
    test('moves the cursor one column left', () {
      final terminal = newTerminal(20, 5);
      terminal.write('abc');

      terminal.write('\x08');

      expect(terminal.buffer.cursorX, equals(2));
      expect(terminal.buffer.cursorY, equals(0));
    });

    test('is a no-op at the left margin of an unwrapped line', () {
      final terminal = newTerminal(20, 5);
      terminal.write('\x1b[1;1H');

      terminal.write('\x08');

      expect(terminal.buffer.cursorX, equals(0));
      expect(terminal.buffer.cursorY, equals(0));
    });

    test('clears the pending wrap without skipping a cell', () {
      final terminal = newTerminal(20, 5);
      terminal.write('x' * 20); // cursor rests past the last column
      expect(terminal.buffer.cursorX, equals(19)); // the getter clamps it

      terminal.write('\x08');

      // The cursor was already drawn on the last column, so backspace only
      // clears the pending wrap and stays on that column. This is what makes
      // the `\b \b` erase pattern line editors emit delete the right
      // character: the space overwrites the last column.
      expect(terminal.buffer.cursorX, equals(19));
      expect(cpr(terminal), equals('\x1b[1;20R'));

      terminal.write(' \x08');
      expect(terminal.buffer.lines[0].toString().trimRight(), equals('x' * 19));
      expect(terminal.buffer.cursorX, equals(19));
    });

    test('does not leave the cursor on the filler cell of a wide character',
        () {
      final terminal = newTerminal(20, 5);
      // 0: 'a' 1: '中' (head) 2: filler 3: 'b' → cursor at 4
      terminal.write('a中b');
      expect(terminal.buffer.cursorX, equals(4));

      terminal.write('\x08');
      expect(terminal.buffer.cursorX, equals(3)); // on 'b'

      terminal.write('\x08');
      expect(terminal.buffer.cursorX, equals(1)); // on '中', not the filler at 2

      terminal.write('\x08');
      expect(terminal.buffer.cursorX, equals(0)); // on 'a'
    });

    test('wraps back to the end of the line a wrapped line came from', () {
      final terminal = newTerminal(20, 5);
      terminal.write('\$ ');
      terminal.write('a' * 25); // soft-wraps: 20 columns on L0, 7 on L1
      terminal.write('\r'); // the program pulls the cursor to column 0 of L1

      terminal.write('\x08');

      expect(terminal.buffer.cursorX, equals(19));
      expect(terminal.buffer.cursorY, equals(0));
      expect(cpr(terminal), equals('\x1b[1;20R'));

      // The character the program deletes next is the one under the cursor.
      terminal.write('Z');
      expect(terminal.buffer.lines[0].toString().codeUnitAt(19), equals(0x5a));
    });

    test('clears the continuation flag of the line it leaves', () {
      final terminal = newTerminal(20, 5);
      terminal.write('a' * 25);
      expect(terminal.buffer.lines[1].isWrapped, isTrue);

      terminal.write('\r');
      terminal.write('\x08');

      // The content no longer overflows onto that line, which is also what
      // erase operations do to the flag.
      expect(terminal.buffer.lines[1].isWrapped, isFalse);
    });

    test(
        'wraps back onto the head cell when the previous line ends with a wide '
        'character', () {
      final terminal = newTerminal(20, 5);
      terminal.write('a' * 18); // head of the next wide char would be 18
      terminal.write('中'); // head at 18, filler at 19, cursor pending
      terminal.write('b'); // wraps onto the next line

      terminal.write('\r'); // column 0 of the continuation line
      terminal.write('\x08');

      expect(terminal.buffer.cursorX, equals(18));
      expect(terminal.buffer.cursorY, equals(0));
      expect(cpr(terminal), equals('\x1b[1;19R'));
    });

    test('does not wrap back from the top of the viewport', () {
      final terminal = newTerminal(20, 2);
      // Two full lines, then a newline scrolls the first one out of the
      // viewport, leaving a wrapped continuation at the top row.
      terminal.write('a' * 20);
      terminal.write('b' * 20); // 'b' line is a continuation of the 'a' line
      terminal.write('\r\n');
      expect(
          terminal.buffer.lines[terminal.buffer.scrollBack].isWrapped, isTrue);

      terminal.write('\x1b[1;1H'); // row 0, column 0 of the viewport
      terminal.write('\x08');

      // The line it wrapped from is out of reach: moving to the last column of
      // the current row would teleport the cursor to the right instead.
      expect(terminal.buffer.cursorX, equals(0));
      expect(terminal.buffer.cursorY, equals(0));
    });

    test('does not wrap back past the top of a scroll region', () {
      final terminal = newTerminal(20, 5);
      terminal.write('\x1b[2;4r'); // scroll region rows 2-4 (1-based)
      terminal.write('a' * 21); // row 1 is a continuation of row 0
      terminal.write('\r');
      expect(terminal.buffer.cursorY, equals(1));

      terminal.write('\x08');

      // The line it wrapped from is above the scroll region: the cursor stays
      // at the region's top row instead of jumping out of it.
      expect(terminal.buffer.cursorX, equals(0));
      expect(terminal.buffer.cursorY, equals(1));
    });
  });
}
