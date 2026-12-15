import 'package:test/test.dart';
import 'package:kterm/src/terminal.dart';

void main() {
  test('reflow() can reflow a single line', () {
    final terminal = Terminal();

    terminal.write('1234567890abcdefg');
    terminal.resize(10, 10);

    expect(terminal.buffer.lines[0].toString(), '1234567890');
    expect(terminal.buffer.lines[1].toString(), 'abcdefg');
    expect(terminal.buffer.lines[0].isWrapped, isFalse);
    expect(terminal.buffer.lines[1].isWrapped, isTrue);

    terminal.resize(13, 10);

    expect(terminal.buffer.lines[0].toString(), '1234567890abc');
    expect(terminal.buffer.lines[1].toString(), 'defg');
    expect(terminal.buffer.lines[0].isWrapped, isFalse);
    expect(terminal.buffer.lines[1].isWrapped, isTrue);

    terminal.resize(20, 10);

    expect(terminal.buffer.lines[0].toString(), '1234567890abcdefg');
    expect(terminal.buffer.lines[0].isWrapped, isFalse);
  });

  test('reflow() can reflow a single line to multiple lines', () {
    final terminal = Terminal();

    terminal.write('1234567890abcdefg');
    terminal.resize(5, 10);

    expect(terminal.buffer.lines[0].toString(), '12345');
    expect(terminal.buffer.lines[1].toString(), '67890');
    expect(terminal.buffer.lines[2].toString(), 'abcde');
    expect(terminal.buffer.lines[3].toString(), 'fg');

    expect(terminal.buffer.lines[0].isWrapped, isFalse);
    expect(terminal.buffer.lines[1].isWrapped, isTrue);
    expect(terminal.buffer.lines[2].isWrapped, isTrue);
    expect(terminal.buffer.lines[3].isWrapped, isTrue);

    terminal.resize(6, 10);

    expect(terminal.buffer.lines[0].toString(), '123456');
    expect(terminal.buffer.lines[1].toString(), '7890ab');
    expect(terminal.buffer.lines[2].toString(), 'cdefg');

    expect(terminal.buffer.lines[0].isWrapped, isFalse);
    expect(terminal.buffer.lines[1].isWrapped, isTrue);
    expect(terminal.buffer.lines[2].isWrapped, isTrue);
  });

  test('reflow() can reflow wide characters', () {
    final terminal = Terminal();

    terminal.write('床前明月光疑是地上霜');
    terminal.resize(10, 10);

    expect(terminal.buffer.lines[0].toString(), '床前明月光');
    expect(terminal.buffer.lines[1].toString(), '疑是地上霜');

    terminal.resize(9, 10);

    expect(terminal.buffer.lines[0].toString(), '床前明月');
    expect(terminal.buffer.lines[1].toString(), '光疑是地');
    expect(terminal.buffer.lines[2].toString(), '上霜');

    terminal.resize(11, 10);

    expect(terminal.buffer.lines[0].toString(), '床前明月光');
    expect(terminal.buffer.lines[1].toString(), '疑是地上霜');

    terminal.resize(13, 10);
    expect(terminal.buffer.lines[0].toString(), '床前明月光疑');
    expect(terminal.buffer.lines[1].toString(), '是地上霜');
  });

  test('lines has correct length after reflow', () {
    final terminal = Terminal();

    terminal.write('1234567890abcdefg');
    terminal.resize(10, 10);

    for (var i = 0; i < 10; i++) {
      expect(terminal.buffer.lines[i].length, 10);
    }

    terminal.resize(13, 10);
    for (var i = 0; i < 10; i++) {
      expect(terminal.buffer.lines[i].length, 13);
    }
  });

  test('reflow() is a no-op when width does not change', () {
    final terminal = Terminal();

    terminal.write('hello world');
    terminal.resize(80, 10);
    final textBefore = terminal.buffer.getText();

    // Resize to same width — should not change anything
    terminal.resize(80, 10);
    expect(terminal.buffer.getText(), equals(textBefore));
    expect(terminal.buffer.lines[0].toString(), 'hello world');
  });

  test('reflow() handles 1-column terminal', () {
    final terminal = Terminal();

    terminal.write('hello');
    terminal.resize(1, 10);

    expect(terminal.buffer.lines[0].toString(), 'h');
    expect(terminal.buffer.lines[1].toString(), 'e');
    expect(terminal.buffer.lines[2].toString(), 'l');
    expect(terminal.buffer.lines[3].toString(), 'l');
    expect(terminal.buffer.lines[4].toString(), 'o');
  });

  test('reflow() merges multiple logical lines on widening', () {
    final terminal = Terminal();

    // Two separate logical lines (use CRLF so cursor starts at col 0)
    terminal.write('hello\r\nworld');
    // Now shrink so "hello" wraps
    terminal.resize(3, 10);
    expect(terminal.buffer.lines[0].toString(), 'hel');
    expect(terminal.buffer.lines[1].toString(), 'lo');
    expect(terminal.buffer.lines[1].isWrapped, isTrue);
    expect(terminal.buffer.lines[2].toString(), 'wor');
    expect(terminal.buffer.lines[2].isWrapped, isFalse);

    // Widen enough to merge everything
    terminal.resize(15, 10);
    expect(terminal.buffer.lines[0].toString(), 'hello');
    expect(terminal.buffer.lines[1].toString(), 'world');
    expect(terminal.buffer.lines[0].isWrapped, isFalse);
    expect(terminal.buffer.lines[1].isWrapped, isFalse);
  });

  test('reflow() handles wide character at exact boundary', () {
    final terminal = Terminal();

    // 5 CJK chars = 10 cells. Resize to 10 cols should fit all on one line.
    terminal.write('床前明月光');
    terminal.resize(10, 10);
    expect(terminal.buffer.lines[0].toString(), '床前明月光');

    // Resize to 9 cols: "床前明月" = 8 cells, "光" starts new line
    terminal.resize(9, 10);
    expect(terminal.buffer.lines[0].toString(), '床前明月');
    expect(terminal.buffer.lines[1].toString(), '光');
  });

  test('reflow() preserves content across multiple resizes', () {
    final terminal = Terminal();

    final text = 'The quick brown fox jumps over the lazy dog';
    terminal.write(text);

    // Cycle through various widths
    for (final w in [80, 40, 20, 10, 5, 1, 5, 10, 20, 40, 80]) {
      terminal.resize(w, 10);
    }

    // After final resize to 80, original text should be intact
    expect(terminal.buffer.lines[0].toString(), text);
  });

  test('reflow() keeps chunk-boundary anchors on the following line', () {
    final terminal = Terminal();
    terminal.resize(10, 3);
    terminal.write('abcdefghijklmnopqrst');

    final wrappedLine = terminal.buffer.lines[1];
    final anchors = [for (var i = 0; i < 10; i++) wrappedLine.createAnchor(i)];

    terminal.resize(5, 3);

    for (var i = 0; i < 10; i++) {
      final line = terminal.buffer.lines[2 + i ~/ 5];
      expect(anchors[i].line, same(line), reason: 'anchor $i owner');
      expect(anchors[i].x, equals(i % 5), reason: 'anchor $i x');
    }
  });
}
