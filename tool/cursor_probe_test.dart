import 'package:kterm/kterm.dart';
import 'package:kterm/src/utils/unicode_v11.dart';
import 'package:test/test.dart';

/// Manual diagnostic probe for the shell-interaction bugs (cursor jumping,
/// paste, backspace, CPR). Run with `flutter test tool/cursor_probe_test.dart`
/// (not `dart test`: kterm pulls in `dart:ui`, so only the Flutter test
/// runner can compile it); it lives outside `test/` so the default test run
/// never collects it.
///
/// The probe scripts a fake [Shell] that feeds everything kterm sends back
/// through `terminal.write`, approximating an interactive pty. The printed
/// state is diagnostic context for understanding behavior — it is not the
/// spec. The few `expect`s are only structural invariants (things that must
/// never regress), not expectations about what a shell "should" look like.

/// Makes control bytes visible in captured output.
String show(String s) => s
    .replaceAll('\x1b', '<ESC>')
    .replaceAll('\r', '<CR>')
    .replaceAll('\n', '<LF>')
    .replaceAll('\x07', '<BEL>')
    .replaceAll('\x7f', '<DEL>')
    .replaceAll('\x08', '<BS>');

/// An approximate line-mode shell: local echo, CRLF + prompt on Enter,
/// `\b \b` on DEL. Bracketed-paste markers are consumed. NOTE: a real
/// bracketed-paste-aware shell does NOT execute newlines inside the markers;
/// this fake does, so paste sections print a warning.
class Shell {
  Shell(this.terminal);

  final Terminal terminal;

  void feed(String bytes) {
    var data = bytes
        .replaceAll('\x1b[200~', '')
        .replaceAll('\x1b[201~', '')
        .replaceAll('\x7f', '\b \b'); // what a shell echoes for DEL
    if (data.isEmpty) return;
    if (data == '\r') {
      terminal.write('\r\n\$ ');
      return;
    }
    terminal.write(data.replaceAll('\r', '\r\n\$ '));
  }
}

/// Prints the visible text of viewport row [row] (`·` marks a filler cell
/// of a wide character) and its wrap flag.
void dumpLine(Buffer buffer, int row, [String label = 'row']) {
  final line = buffer.lines[buffer.scrollBack + row];
  final text = StringBuffer();
  for (var i = 0; i < line.length; i++) {
    final cp = line.getCodePoint(i);
    if (cp == 0) {
      text.write('·');
    } else {
      text.write(String.fromCharCode(cp));
    }
  }
  var trailing = text.length;
  while (trailing > 0) {
    if (line.getWidth(trailing - 1) == 0 &&
        line.getCodePoint(trailing - 1) == 0) {
      trailing--;
    } else {
      break;
    }
  }
  print('  $label $row: "${text.toString().substring(0, trailing)}" '
      'isWrapped=${line.isWrapped}');
}

void dumpCursor(Buffer buffer, [String label = 'cursor']) {
  print('  $label: painted=(x=${buffer.cursorX}, y=${buffer.cursorY}) '
      'cpr=(${buffer.reportedCursorY};${buffer.reportedCursorX})');
}

void main() {
  test('cursor probe (manual diagnostics — output is context, not spec)', () {
    final sentToRemote = <String>[];
    late Shell shell;
    final terminal = Terminal(onOutput: (bytes) {
      sentToRemote.add(bytes);
      shell.feed(bytes);
    });
    shell = Shell(terminal);

    print('=== kterm cursor probe ===');
    print('viewport: ${terminal.viewWidth}x${terminal.viewHeight}  '
        'unicode: ${UnicodeV11().version}');

    // ── §1 typing at a prompt ────────────────────────────────────────
    print('\n== §1 typing at a prompt ==');
    terminal.textInput('ls');
    terminal.textInput('\r'); // Enter
    terminal.textInput('中文'); // CJK echo
    dumpLine(terminal.buffer, 0, 'prompt line');
    dumpLine(terminal.buffer, 1, 'prompt line');
    dumpCursor(terminal.buffer);

    // ── §2 CPR round trip: ask where the cursor is, go back there ────
    print('\n== §2 CPR -> CUP round trip ==');
    for (var i = 0; i < 3; i++) {
      final paintedX = terminal.buffer.cursorX;
      final paintedY = terminal.buffer.cursorY;
      sentToRemote.clear();
      terminal.write('\x1b[6n');
      final cpr = sentToRemote.join();
      final match = RegExp(r'\x1b\[(\d+);(\d+)R').firstMatch(cpr);
      print('  CPR bytes: ${show(cpr)}');
      expect(match, isNotNull, reason: 'terminal must answer DSR 6 with CPR');
      final row = int.parse(match!.group(1)!);
      final col = int.parse(match.group(2)!);
      // The application re-positions the cursor with the CPR it just got.
      // NOTE: CUP row-only (`ESC[{row}H`) resets the column to 1, so the
      // split `[{row}H` + `[{col}G` sequence must be written as a single
      // combined `[{row};{col}H` to land on the right cell.
      terminal.write('\x1b[${row};${col}H');
      // Invariant: repositioning to the reported cell must not move the
      // painted cursor. CPR is 1-based, Buffer coordinates are 0-based.
      expect(terminal.buffer.cursorX, equals(paintedX),
          reason: 'repositioning to the reported cell '
              'must not move the painted cursor');
      expect(terminal.buffer.cursorY, equals(paintedY));
      print('  round trip $i stable: row=$row col=$col');
    }

    // ── §3 soft wrap and the cursor parked past the last column ──────
    print('\n== §3 soft wrap / pending wrap ==');
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('x' * terminal.viewWidth); // exactly one full row
    dumpCursor(terminal.buffer, 'after full row');
    print('  (the CPR column above is what the painter draws; a raw cursor '
        'parked past the last column is clamped)');
    sentToRemote.clear();
    terminal.write('\x1b[6n');
    print('  CPR answer: ${show(sentToRemote.join())}');
    terminal.write('A stays on a new row'); // CPR is read-only: pending wrap
    dumpLine(terminal.buffer, 0, 'line 0');
    dumpLine(terminal.buffer, 1, 'line 1');

    // ── §4 paste: what actually reaches the program ──────────────────
    print('\n== §4 paste ==');
    terminal.write('\x1b[2J\x1b[H');
    sentToRemote.clear();
    terminal.paste('ls -al');
    print('  paste, mode off: ${show(sentToRemote.join())}');
    print('  (multi-char IME commits at widget level now take the textInput '
        'path instead of paste(); see test/src/terminal_view_input_test.dart)');

    terminal.write('\x1b[?2004h');
    sentToRemote.clear();
    terminal.paste('echo one\necho two');
    print('  paste, mode on:  ${show(sentToRemote.join())}');
    print('  WARNING: the fake shell below executes the CR inside the '
        'brackets; a real bracketed-paste-aware shell would not.');
    dumpLine(terminal.buffer, 0, 'line 0');
    dumpLine(terminal.buffer, 1, 'line 1');
    terminal.write('\x1b[?2004l');

    // ── §5 backspace semantics ───────────────────────────────────────
    print('\n== §5 backspace ==');
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('abcde');
    terminal.write('\x08 \x08'); // what readline's DEL echo does
    dumpLine(terminal.buffer, 0, 'after \\b \\b');
    dumpCursor(terminal.buffer);

    // backspace out of a soft-wrapped continuation line
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('1234567890' * (terminal.viewWidth ~/ 10)); // full row
    terminal.write('ab'); // continuation row
    dumpCursor(terminal.buffer, 'on continuation row');
    terminal.write('\x08\x08'); // back to column 0 of the continuation row
    dumpCursor(terminal.buffer, 'at column 0');
    terminal.write('\x08'); // moves onto the previous row's last cell
    dumpCursor(terminal.buffer, 'after leaving wrap');
    dumpLine(terminal.buffer, 0, 'previous row');
    dumpLine(terminal.buffer, 1, 'continuation row');

    // backspace must not rest on the filler half of a wide character
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('中'); // occupies columns 0-1, column 1 is filler
    dumpCursor(terminal.buffer, 'after CJK');
    terminal.write('\x08');
    dumpCursor(terminal.buffer, 'after backspace');

    // ── §6 erase through the cursor ──────────────────────────────────
    print('\n== §6 EL 1 / ED 1 (erase through cursor) ==');
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('ABCDE');
    terminal.write('\x1b[1;3H'); // onto 'C'
    terminal.write('\x1b[1K'); // erase line start..cursor, inclusive
    dumpLine(terminal.buffer, 0, 'after EL 1');

    terminal.write('\x1b[2J\x1b[H');
    terminal.write('row one\nrow two\nrow three');
    terminal.write('\x1b[2;3H'); // row 2, column 3 (onto the 'w' of 'two')
    terminal.write('\x1b[1J'); // erase scrollback..cursor, inclusive
    dumpLine(terminal.buffer, 0, 'after ED 1');
    dumpLine(terminal.buffer, 1, 'after ED 1');
    dumpLine(terminal.buffer, 2, 'after ED 1');

    // ── §7 ambiguous-width knob ──────────────────────────────────────
    print('\n== §7 ambiguous width knob ==');
    terminal.ambiguousCharacterWidth = false;
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('★①→ ±'); // default: one cell each
    dumpLine(terminal.buffer, 0, 'ambiguous=1');
    dumpCursor(terminal.buffer);
    // 6 code points, one cell each → cursor after column 5 (x == 5).
    expect(terminal.buffer.cursorX, equals(5));

    terminal.ambiguousCharacterWidth = true;
    terminal.write('\x1b[2J\x1b[H');
    terminal.write('★①→ ±中'); // knob: ambiguous cells take two columns
    dumpLine(terminal.buffer, 0, 'ambiguous=2');
    dumpCursor(terminal.buffer);
    // ★ ① → ± are 4 ambiguous cells ×2 = 8, the space is 1, CJK 中 is 2 → 11.
    expect(terminal.buffer.cursorX, equals(11));

    terminal.ambiguousCharacterWidth = false;

    print('\n=== probe done ===');
  });
}
