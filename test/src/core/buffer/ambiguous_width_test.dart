import 'package:kterm/kterm.dart';
import 'package:test/test.dart';

void main() {
  group('ambiguous width', () {
    test('Given default terminal, When ★ written, Then it occupies one cell',
        () {
      final terminal = Terminal();
      terminal.write('★');

      expect(terminal.buffer.cursorX, equals(1));
      expect(terminal.buffer.currentLine.getWidth(0), equals(1));
    });

    test(
        'Given ambiguous width enabled in constructor, When ★ written, Then it occupies two cells',
        () {
      final terminal = Terminal(ambiguousCharacterWidth: true);
      terminal.write('★');

      expect(terminal.buffer.cursorX, equals(2));
      expect(terminal.buffer.currentLine.getWidth(0), equals(2));
      // the filler cell of the wide character
      expect(terminal.buffer.currentLine.getWidth(1), equals(0));
    });

    test(
        'Given ambiguous width enabled, When box drawing and powerline glyphs written, Then they occupy two cells',
        () {
      final terminal = Terminal(ambiguousCharacterWidth: true);
      terminal.write('─\u{E0B0}①→±');

      expect(terminal.buffer.cursorX, equals(10));
    });

    test(
        'Given ambiguous width enabled, When CJK written, Then it still occupies two cells',
        () {
      final terminal = Terminal(ambiguousCharacterWidth: true);
      terminal.write('中文');

      expect(terminal.buffer.cursorX, equals(4));
    });

    test(
        'Given ambiguous width enabled, When combining marks written, Then they stay zero width (filtered)',
        () {
      final terminal = Terminal(ambiguousCharacterWidth: true);
      // U+0301 combining acute and U+FE0F variation selector are both in the
      // ambiguous ranges of East Asian Width but must not gain width.
      terminal.write('a\u0301b\uFE0F');

      expect(terminal.buffer.cursorX, equals(2));
      expect(terminal.buffer.currentLine.getCodePoint(0), equals(0x61)); // a
      expect(terminal.buffer.currentLine.getCodePoint(1), equals(0x62)); // b
    });

    test(
        'Given ambiguous width toggled mid-session, Then only later writes use the new width',
        () {
      final terminal = Terminal();
      terminal.write('★');
      expect(terminal.buffer.cursorX, equals(1));

      terminal.ambiguousCharacterWidth = true;
      terminal.write('★');
      expect(terminal.buffer.cursorX, equals(3));

      terminal.ambiguousCharacterWidth = false;
      terminal.write('★');
      expect(terminal.buffer.cursorX, equals(4));
    });

    test(
        'Given alt buffer, When ambiguous width toggled, Then alt buffer uses it too',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[?1049h');
      expect(terminal.isUsingAltBuffer, isTrue);

      terminal.ambiguousCharacterWidth = true;
      terminal.write('★');

      expect(terminal.buffer.cursorX, equals(2));
    });

    test(
        'Given ambiguous width setter, When value changes, Then listeners notified',
        () {
      final terminal = Terminal();
      var notifyCount = 0;
      terminal.addListener(() => notifyCount++);

      terminal.ambiguousCharacterWidth = true;
      expect(notifyCount, equals(1));

      // setting the same value again does nothing
      terminal.ambiguousCharacterWidth = true;
      expect(notifyCount, equals(1));
    });

    test(
        'Given ambiguous width enabled at wide-char line boundary, When ★ written at last column, Then it wraps like any wide character',
        () {
      final terminal = Terminal(ambiguousCharacterWidth: true);
      terminal.resize(10, 10);

      terminal.write('123456789'); // cursor at column 9 (last column)
      terminal.write('★'); // does not fit in one cell -> wraps

      expect(terminal.buffer.cursorX, equals(2));
      expect(terminal.buffer.cursorY, equals(1));
      // isWrapped marks the continuation line (see Buffer.writeChar / reflow)
      expect(
        terminal.buffer.lines[terminal.buffer.height - terminal.viewHeight + 1]
            .isWrapped,
        isTrue,
      );
    });
  });
}
