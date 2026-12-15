import 'package:test/test.dart';
import 'package:kterm/kterm.dart';

void main() {
  group('BufferLine.getText()', () {
    test('should return the text', () {
      final terminal = Terminal();
      terminal.write('Hello World');
      expect(terminal.buffer.lines[0].getText(), 'Hello World');
    });

    test('getText() should support wide characters', () {
      final text = '😀😁😂🤣😃';
      final terminal = Terminal();
      terminal.write(text);
      expect(terminal.buffer.lines[0].getText(), equals(text));
    });

    test('can specify a range', () {
      final terminal = Terminal();
      terminal.write('Hello World');
      expect(terminal.buffer.lines[0].getText(0, 5), 'Hello');
    });

    test('can handle invalid ranges', () {
      final terminal = Terminal();
      terminal.write('Hello World');
      expect(terminal.buffer.lines[0].getText(0, 100), 'Hello World');
    });

    test('can handle negative ranges', () {
      final terminal = Terminal();
      terminal.write('Hello World');
      expect(terminal.buffer.lines[0].getText(-100, 100), 'Hello World');
    });

    test('can handle reversed ranges', () {
      final terminal = Terminal();
      terminal.write('Hello World');
      expect(terminal.buffer.lines[0].getText(5, 0), '');
    });
  });

  group('BufferLine.getTrimmedLength()', () {
    test('can get trimmed length', () {
      final line = BufferLine(10);

      final text = 'ABCDEF';

      for (var i = 0; i < text.length; i++) {
        line.setCodePoint(i, text.codeUnitAt(i));
      }

      expect(line.getTrimmedLength(), equals(text.length));
    });

    test('can get trimmed length with wide characters', () {
      final terminal = Terminal();
      final text = '😀😁😂🤣😃';

      terminal.write(text);

      expect(terminal.buffer.lines[0].getTrimmedLength(), equals(text.length));
    });

    test('can handle length larger than the line', () {
      final line = BufferLine(10);

      final text = 'ABCDEF';

      for (var i = 0; i < text.length; i++) {
        line.setCodePoint(i, text.codeUnitAt(i));
      }

      expect(line.getTrimmedLength(1000), equals(text.length));
    });

    test('can handle negative start', () {
      final line = BufferLine(10);

      final text = 'ABCDEF';

      for (var i = 0; i < text.length; i++) {
        line.setCodePoint(i, text.codeUnitAt(i));
      }

      expect(line.getTrimmedLength(-1000), equals(0));
    });
  });

  group('BufferLine.resize', () {
    test('can resize', () {
      final line = BufferLine(10);

      final text = 'ABCDEF';

      for (var i = 0; i < text.length; i++) {
        line.setCodePoint(i, text.codeUnitAt(i));
      }

      line.resize(20);

      expect(line.length, equals(20));
    });
  });

  group('Buffer.createAnchor', () {
    test('works', () {
      final terminal = Terminal();
      final line = terminal.buffer.lines[3];
      final anchor = line.createAnchor(5);

      terminal.insertLines(5);
      expect(anchor.x, 5);
      expect(anchor.y, 8);

      terminal.buffer.clear();
      expect(line.attached, false);
      expect(anchor.attached, false);
    });
  });

  group('BufferLine cell accessors', () {
    test(
        'Given a line, When color and attribute fields are set, Then getters '
        'return them', () {
      final line = BufferLine(4);
      line.setForeground(1, 0x123456);
      line.setBackground(1, 0x654321);
      line.setAttributes(1, CellAttr.bold | CellAttr.italic);

      expect(line.getForeground(1), equals(0x123456));
      expect(line.getBackground(1), equals(0x654321));
      expect(line.getAttributes(1), equals(CellAttr.bold | CellAttr.italic));
    });

    test(
        'Given a line, When underline style and color are set, Then getters '
        'return them', () {
      final line = BufferLine(4);
      line.setUnderlineStyle(2, CellAttr.underlineStyleCurly);
      line.setUnderlineColor(2, 0x112233);

      expect(line.getUnderlineStyle(2), equals(CellAttr.underlineStyleCurly));
      expect(line.getUnderlineColor(2), equals(0x112233));
    });

    test(
        'Given a line, When image data and hyperlink id are set, Then getters '
        'return them', () {
      final line = BufferLine(4);
      final packed = CellImage.packImageData(7, 9);
      line.setImageData(0, packed);
      line.setHyperlinkId(0, 42);

      expect(line.getImageData(0), equals(packed));
      expect(line.getHyperlinkId(0), equals(42));
    });

    test(
        'Given a line, When setContent is used, Then content, codepoint and '
        'width are decoded', () {
      final line = BufferLine(4);
      line.setContent(0, 0x41 | (1 << CellContent.widthShift));

      expect(line.getContent(0), equals(0x41 | (1 << CellContent.widthShift)));
      expect(line.getCodePoint(0), equals(0x41));
      expect(line.getWidth(0), equals(1));
    });

    test('Given a line, When setCodePoint is used, Then width matches wcwidth',
        () {
      final line = BufferLine(4);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x4E2D); // 中

      expect(line.getCodePoint(0), equals(0x41));
      expect(line.getWidth(0), equals(1));
      expect(line.getCodePoint(1), equals(0x4E2D));
      expect(line.getWidth(1), equals(2));
    });

    test(
        'Given a line, When setCell is called with a style, Then every cell '
        'field matches', () {
      final line = BufferLine(4);
      final style = CursorStyle(
        foreground: 10,
        background: 20,
        attrs: CellAttr.italic,
        underlineStyle: CellAttr.underlineStyleDouble,
        underlineColor: 0x303030,
        hyperlinkId: 40,
      );
      line.setCell(0, 0x41, 1, style);

      expect(line.getCodePoint(0), equals(0x41));
      expect(line.getWidth(0), equals(1));
      expect(line.getForeground(0), equals(10));
      expect(line.getBackground(0), equals(20));
      expect(line.getAttributes(0), equals(CellAttr.italic));
      expect(line.getUnderlineStyle(0), equals(CellAttr.underlineStyleDouble));
      expect(line.getUnderlineColor(0), equals(0x303030));
      expect(line.getHyperlinkId(0), equals(40));
      expect(line.getImageData(0), equals(0));
    });

    test(
        'Given a line, When setCellData is called, Then createCellData '
        'round-trips every field', () {
      final line = BufferLine(4);
      final data = CellData(
        foreground: 1,
        background: 2,
        flags: 3,
        content: 4,
        underlineStyle: 5,
        underlineColor: 6,
        imageData: 7,
        hyperlinkId: 8,
      );
      line.setCellData(3, data);
      final out = line.createCellData(3);

      expect(out.foreground, equals(1));
      expect(out.background, equals(2));
      expect(out.flags, equals(3));
      expect(out.content, equals(4));
      expect(out.underlineStyle, equals(5));
      expect(out.underlineColor, equals(6));
      expect(out.imageData, equals(7));
      expect(out.hyperlinkId, equals(8));
    });
  });

  group('BufferLine.eraseRange', () {
    test(
        'Given a wide char, When erasing its filler cell, Then the head cell '
        'is cleared too', () {
      final line = BufferLine(6);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x4E2D); // wide head at 1-2
      line.setCodePoint(2, 0);
      final style = CursorStyle(background: 0x112233);

      line.eraseRange(2, 4, style);

      expect(line.getWidth(1), equals(0));
      expect(line.getCodePoint(1), equals(0));
      expect(line.getBackground(1), equals(0x112233));
    });

    test(
        'Given a wide char, When erasing through its head cell, Then the '
        'head cell is cleared', () {
      final line = BufferLine(6);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x4E2D);
      line.setCodePoint(2, 0);
      final style = CursorStyle(background: 0x445566);

      line.eraseRange(0, 2, style);

      expect(line.getCodePoint(0), equals(0));
      expect(line.getCodePoint(1), equals(0));
      expect(line.getWidth(1), equals(0));
    });

    test('Given end beyond the line length, When erasing, Then it is clamped',
        () {
      final line = BufferLine(4);
      for (var i = 0; i < 4; i++) {
        line.setCodePoint(i, 0x41 + i);
      }
      final style = CursorStyle(background: 9);

      line.eraseRange(1, 100, style);

      expect(line.getCodePoint(0), equals(0x41));
      expect(line.getCodePoint(1), equals(0));
      expect(line.getCodePoint(3), equals(0));
      expect(line.getBackground(3), equals(9));
    });
  });

  group('BufferLine.removeCells', () {
    test(
        'Given a line, When cells are removed, Then the tail shifts left and '
        'is cleared with the style', () {
      final line = BufferLine(6);
      for (var i = 0; i < 6; i++) {
        line.setCodePoint(i, 0x41 + i); // ABCDEF
      }
      final style = CursorStyle(background: 7);

      line.removeCells(1, 2, style);

      expect(line.getText(0, 6), equals('ADEF'));
      expect(line.getBackground(4), equals(7));
      expect(line.getBackground(5), equals(7));
    });

    test(
        'Given anchors inside the removed range, When removing, Then every '
        'one of them is disposed (snapshot iteration)', () {
      final line = BufferLine(6);
      final a0 = line.createAnchor(0);
      final a1 = line.createAnchor(1);
      final a2 = line.createAnchor(2);
      final a3 = line.createAnchor(5);

      line.removeCells(1, 2);

      expect(a0.line, same(line));
      expect(a0.x, equals(0));
      expect(a1.line, isNull);
      expect(a2.line, isNull);
      expect(a3.line, same(line));
      expect(a3.x, equals(3));
      expect(line.anchors, equals([a0, a3]));
    });

    test(
        'Given removing right after a wide head, When removing, Then the '
        'head cell is cleared', () {
      final line = BufferLine(6);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x4E2D);
      line.setCodePoint(2, 0);
      line.setCodePoint(3, 0x44);

      line.removeCells(2, 1);

      expect(line.getWidth(1), equals(0));
      expect(line.getCodePoint(1), equals(0));
    });
  });

  group('BufferLine.insertCells', () {
    test(
        'Given a line, When cells are inserted, Then cells shift right and '
        'the inserted region is cleared', () {
      final line = BufferLine(6);
      for (var i = 0; i < 6; i++) {
        line.setCodePoint(i, 0x41 + i); // ABCDEF
      }
      final style = CursorStyle(background: 9);

      line.insertCells(2, 2, style);

      expect(line.getText(0, 6), equals('ABCD'));
      expect(line.getCodePoint(4), equals(0x43)); // C
      expect(line.getCodePoint(5), equals(0x44)); // D
      expect(line.getBackground(2), equals(9));
      expect(line.getBackground(3), equals(9));
    });

    test(
        'Given anchors after the inserted range, When inserting, Then they '
        'shift and out-of-range anchors are disposed', () {
      final line = BufferLine(6);
      final a0 = line.createAnchor(0);
      final a1 = line.createAnchor(1);
      final a2 = line.createAnchor(2);
      final a4 = line.createAnchor(4);
      final a5 = line.createAnchor(5);

      line.insertCells(1, 2);

      expect(a0.x, equals(0));
      expect(a1.x, equals(1));
      expect(a2.x, equals(2));
      expect(a4.line, isNull);
      expect(a5.line, isNull);
      expect(line.anchors, equals([a0, a1, a2]));
    });

    test(
        'Given inserting after a wide head, When inserting, Then the head '
        'cell is cleared', () {
      final line = BufferLine(6);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x4E2D);
      line.setCodePoint(2, 0);
      line.setCodePoint(3, 0x44);

      line.insertCells(2, 1);

      expect(line.getWidth(1), equals(0));
      expect(line.getCodePoint(1), equals(0));
    });

    test(
        'Given the last cell is a wide head, When inserting, Then it is '
        'cleared', () {
      final line = BufferLine(4);
      line.setCodePoint(0, 0x41);
      line.setCodePoint(1, 0x42);
      line.setCodePoint(2, 0x4E2D);
      line.setCodePoint(3, 0);

      line.insertCells(0, 1);

      expect(line.getWidth(3), equals(0));
      expect(line.getCodePoint(3), equals(0));
    });
  });

  group('BufferLine.resize anchors', () {
    test(
        'Given growing reallocates, When resized, Then old content is '
        'preserved', () {
      final line = BufferLine(4);
      line.setCodePoint(0, 0x41);

      line.resize(200);

      expect(line.length, equals(200));
      expect(line.getCodePoint(0), equals(0x41));
    });

    test(
        'Given anchors past the new length, When shrinking, Then they are '
        'repositioned to the new length', () {
      final line = BufferLine(6);
      final a2 = line.createAnchor(2);
      final a3 = line.createAnchor(3);
      final a5 = line.createAnchor(5);

      line.resize(2);

      expect(a2.x, equals(2));
      expect(a3.x, equals(2));
      expect(a5.x, equals(2));
    });
  });

  group('BufferLine.dispose', () {
    test(
        'Given a line with anchors, When disposed, Then every anchor is '
        'detached', () {
      final line = BufferLine(4);
      final a = line.createAnchor(1);
      final b = line.createAnchor(2);

      line.dispose();

      expect(a.line, isNull);
      expect(b.line, isNull);
      expect(line.anchors, isEmpty);
    });
  });

  group('CellAnchor', () {
    test(
        'Given a detached anchor, When y or offset is accessed, Then throws '
        'StateError', () {
      final line = BufferLine(4);
      final anchor = line.createAnchor(2)..dispose();

      expect(() => anchor.y, throwsStateError);
      expect(() => anchor.offset, throwsStateError);
      expect(anchor.toString(), equals('CellAnchor(2, detached)'));
    });

    test(
        'Given an attached anchor, When reparented, Then it moves between '
        'line anchor lists', () {
      final l1 = BufferLine(4);
      final l2 = BufferLine(4);
      final anchor = l1.createAnchor(1);

      anchor.reparent(l2, 3);

      expect(l1.anchors, isEmpty);
      expect(l2.anchors, equals([anchor]));
      expect(anchor.line, same(l2));
      expect(anchor.x, equals(3));
    });

    test(
        'Given an anchor on a buffer line, When y/offset/toString are read, '
        'Then they use the line index', () {
      final terminal = Terminal();
      final line = terminal.buffer.lines[3];
      final anchor = line.createAnchor(2);

      expect(anchor.y, equals(3));
      expect(anchor.offset.x, equals(2));
      expect(anchor.offset.y, equals(3));
      expect(anchor.toString(), equals('CellAnchor(2, 3)'));
    });
  });
}
