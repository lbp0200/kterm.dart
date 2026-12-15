import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/kterm.dart';

void main() {
  late Terminal terminal;

  setUp(() {
    terminal = Terminal();
  });

  test('OSC 8 hyperlink start', () {
    terminal.write('\x1b]8;id=example;https://dart.dev\x1b\\');
    terminal.write('X'); // Write a character to apply the hyperlink
    // Check that current cell has hyperlink
    final cell = terminal.buffer.lines[0].createCellData(0);
    expect(cell.hyperlinkId, isNot(equals(0)));
  });

  test('OSC 8 hyperlink end', () {
    terminal.write('\x1b]8;;\x1b\\');
    terminal.write('X');
    final cell = terminal.buffer.lines[0].createCellData(0);
    expect(cell.hyperlinkId, equals(0));
  });

  test('hyperlink with text', () {
    terminal.write('\x1b]8;;https://dart.dev\x1b\\');
    terminal.write('Dart');
    terminal.write('\x1b]8;;\x1b\\');
    expect(terminal.buffer.lines[0].createCellData(0).hyperlinkId,
        equals(terminal.buffer.lines[0].createCellData(3).hyperlinkId));
  });

  test('OSC 8 preserves semicolons in the URI', () {
    terminal.write('\x1b]8;;https://example.com/a;b?x=1;y=2\x1b\\');
    terminal.write('X');
    expect(terminal.hyperlinks.values,
        contains('https://example.com/a;b?x=1;y=2'));
  });

  test('OSC 8 accepts colon-separated params', () {
    terminal.write('\x1b]8;id=abc:foo=bar;https://dart.dev\x1b\\');
    terminal.write('X');
    expect(terminal.hyperlinks.values.single, equals('https://dart.dev'));
  });

  test('DECSC/DECRC restores the active hyperlink', () {
    terminal.write('\x1b]8;;https://dart.dev\x1b\\');
    final hyperlinkId = terminal.cursor.hyperlinkId;
    expect(hyperlinkId, isNot(equals(0)));

    terminal.write('\x1b7');
    terminal.write('\x1b]8;;\x1b\\');
    expect(terminal.cursor.hyperlinkId, equals(0));

    terminal.write('\x1b8');
    expect(terminal.cursor.hyperlinkId, equals(hyperlinkId));

    terminal.write('X');
    expect(terminal.buffer.lines[0].createCellData(0).hyperlinkId,
        equals(hyperlinkId));
  });
}
