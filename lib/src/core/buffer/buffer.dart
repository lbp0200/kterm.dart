/// @docImport 'package:kterm/src/terminal.dart';
library;

import 'dart:math' show max, min;

import 'package:kterm/src/core/buffer/cell_offset.dart';
import 'package:kterm/src/core/buffer/line.dart';
import 'package:kterm/src/core/buffer/range_line.dart';
import 'package:kterm/src/core/buffer/range.dart';
import 'package:kterm/src/core/charset.dart';
import 'package:kterm/src/core/cursor.dart';
import 'package:kterm/src/core/reflow.dart';
import 'package:kterm/src/core/state.dart';
import 'package:kterm/src/utils/circular_buffer.dart';
import 'package:kterm/src/utils/unicode_v11.dart';

/// The frontend-independent screen buffer: holds the line history
/// (scrollback + viewport), the cursor position and the scrolling margins.
/// Screen-relative coordinates (rows within the viewport, such as
/// [cursorY] or [marginTop]) start at 0; methods that take or return
/// buffer positions use absolute line indices, and the `absolute*` getters
/// translate between the two.
class Buffer {
  /// The terminal state this buffer renders.
  final TerminalState terminal;

  /// Maximum number of lines kept in the scrollback buffer.
  final int maxLines;

  /// Whether this is the alternate screen buffer (used by full-screen apps).
  final bool isAltBuffer;

  /// Characters that break selection when calling [getWordBoundary]. If null,
  /// defaults to [defaultWordSeparators].
  final Set<int>? wordSeparators;

  /// Whether East Asian ambiguous-width characters (★ ① → box-drawing, ...
  /// see `UnicodeV11.wcwidth`) occupy two cells instead of one. Only affects
  /// characters written after the value changes; existing cells keep the
  /// width they were written with.
  bool ambiguousCharacterWidth;

  /// Creates a buffer backed by [terminal] with room for [maxLines] lines,
  /// pre-filled with empty lines to fill the viewport.
  Buffer(
    this.terminal, {
    required this.maxLines,
    required this.isAltBuffer,
    this.wordSeparators,
    this.ambiguousCharacterWidth = false,
  }) {
    for (int i = 0; i < terminal.viewHeight; i++) {
      lines.push(_newEmptyLine());
    }

    resetVerticalMargins();
  }

  int _cursorX = 0;

  int _cursorY = 0;

  late int _marginTop;

  late int _marginBottom;

  var _savedCursorX = 0;

  var _savedCursorY = 0;

  CursorStyle _savedCursorStyle = CursorStyle();

  /// The active character set (G0–G3) mapping.
  final charset = Charset();

  /// Width of the viewport in columns. Also the index of the last column.
  int get viewWidth => terminal.viewWidth;

  /// Height of the viewport in rows. Also the index of the last line.
  int get viewHeight => terminal.viewHeight;

  /// lines of the buffer. the length of [lines] should always be equal or
  /// greater than [viewHeight].
  late final lines = IndexAwareCircularBuffer<BufferLine>(maxLines);

  /// Total number of lines in the buffer. Always equal or greater than
  /// [viewHeight].
  int get height => lines.length;

  /// Horizontal position of the cursor relative to the top-left corner of the
  /// screen, starting from 0.
  int get cursorX => _cursorX.clamp(0, terminal.viewWidth - 1);

  /// Vertical position of the cursor relative to the top-left corner of the
  /// screen, starting from 0.
  int get cursorY => _cursorY;

  /// Horizontal position of the cursor in 1-based columns, as applications
  /// expect it: both CPR (DSR 6) and the cursor drawn by the painter count
  /// from 1, and a cursor resting on the pending-wrap column is reported as
  /// the last column.
  int get reportedCursorX => _cursorX >= viewWidth ? viewWidth : _cursorX + 1;

  /// Vertical position of the cursor in 1-based rows, as applications expect
  /// it. Relative to the viewport, like [cursorY].
  int get reportedCursorY => _cursorY + 1;

  /// Index of the first line in the scroll region.
  int get marginTop => _marginTop;

  /// Index of the last line in the scroll region.
  int get marginBottom => _marginBottom;

  /// The number of lines above the viewport.
  int get scrollBack => height - viewHeight;

  /// Vertical position of the cursor relative to the top of the buffer,
  /// starting from 0.
  int get absoluteCursorY => _cursorY + scrollBack;

  /// Absolute index of the first line in the scroll region.
  int get absoluteMarginTop => _marginTop + scrollBack;

  /// Absolute index of the last line in the scroll region.
  int get absoluteMarginBottom => _marginBottom + scrollBack;

  /// Writes data to the _terminal. Terminal sequences or special characters are
  /// not interpreted and directly added to the buffer.
  ///
  /// See also: [Terminal.write]
  void write(String text) {
    for (var char in text.runes) {
      writeChar(char);
    }
  }

  /// Writes a single character to the _terminal. Escape sequences or special
  /// characters are not interpreted and directly added to the buffer.
  ///
  /// See also: [Terminal.writeChar]
  void writeChar(int codePoint) {
    // Filter ASCII control characters, but keep 0 as it's used to fill the second cell of wide characters
    if (codePoint != 0 && (codePoint < 0x20 || codePoint == 0x7F)) {
      return;
    }

    // Filter common zero-width characters and format control characters
    if ((codePoint >= 0x200B && codePoint <= 0x200F) ||
        (codePoint >= 0x202A && codePoint <= 0x202E) ||
        codePoint == 0xFEFF) {
      return;
    }

    codePoint = charset.translate(codePoint);
    final cellWidth = unicodeV11.wcwidth(
      codePoint,
      ambiguousWide: ambiguousCharacterWidth,
    );

    // Filter characters with width <= 0 (control characters, zero-width characters, etc.), but keep 0
    if (codePoint != 0 && cellWidth <= 0) {
      return;
    }

    // Handle wide character boundary issue: wrap before writing if cursor is at the last column
    if (cellWidth == 2 && _cursorX >= terminal.viewWidth - 1) {
      index();
      setCursorX(0);
      if (terminal.autoWrapMode) {
        currentLine.isWrapped = true;
      }
    } else if (_cursorX >= terminal.viewWidth) {
      index();
      setCursorX(0);
      if (terminal.autoWrapMode) {
        currentLine.isWrapped = true;
      }
    }

    final line = currentLine;
    line.setCell(_cursorX, codePoint, cellWidth, terminal.cursor);

    if (_cursorX < viewWidth) {
      _cursorX++;
    }

    if (cellWidth == 2) {
      writeChar(0);
    }
  }

  /// The line at the current cursor position.
  BufferLine get currentLine {
    return lines[absoluteCursorY];
  }

  /// Backspace: moves the cursor left one cell.
  ///
  /// A plain decrement is not enough in the three cases shell line editors
  /// depend on, so this follows xterm/VTE-like semantics:
  /// - at the left margin the cursor does not move (except when the line is a
  ///   soft-wrapped continuation, see below);
  /// - at column 0 of a soft-wrapped line the cursor moves to the end of the
  ///   line it wrapped from, because that is where the character being deleted
  ///   is;
  /// - the cursor never rests on the filler cell of a wide character.
  ///
  /// Stepping back from the pending-wrap column naturally lands on the last
  /// written column.
  void backspace() {
    if (_cursorX == 0) {
      // The line above the viewport top (or above the scroll region) is not
      // reachable, and its wrapped flag belongs to a line we cannot return to:
      // moving to the last column of the *current* line would teleport the
      // cursor to the right instead.
      if (!currentLine.isWrapped || _cursorY <= _marginTop) return;
      currentLine.isWrapped = false;
      _cursorY--;
      _cursorX = viewWidth - 1;
    } else {
      _cursorX--;
    }

    // Skip the filler cell of a wide character: its head cell is the one the
    // cursor can occupy.
    if (_cursorX > 0 && currentLine.getWidth(_cursorX - 1) == 2) {
      _cursorX--;
    }
  }

  /// Erases the viewport from the cursor position to the end of the buffer,
  /// including the cursor position.
  void eraseDisplayFromCursor() {
    eraseLineFromCursor();

    for (var i = absoluteCursorY + 1; i < height; i++) {
      final line = lines[i];
      line.isWrapped = false;
      line.eraseRange(0, viewWidth, CursorStyle());
    }
  }

  /// Erases the viewport from the top-left corner to the cursor, including the
  /// cursor.
  void eraseDisplayToCursor() {
    eraseLineToCursor();

    for (var i = 0; i < _cursorY; i++) {
      final line = lines[i + scrollBack];
      line.isWrapped = false;
      line.eraseRange(0, viewWidth, CursorStyle());
    }
  }

  /// Erases the whole viewport.
  void eraseDisplay() {
    for (var i = 0; i < viewHeight; i++) {
      final line = lines[i + scrollBack];
      line.isWrapped = false;
      line.eraseRange(0, viewWidth, CursorStyle());
    }
  }

  /// Erases the line from the cursor to the end of the line, including the
  /// cursor position.
  void eraseLineFromCursor() {
    currentLine.isWrapped = false;
    currentLine.eraseRange(cursorX, viewWidth, CursorStyle());
  }

  /// Erases the line from the start of the line to the cursor, including the
  /// cursor.
  void eraseLineToCursor() {
    currentLine.isWrapped = false;
    // `eraseRange` ends are exclusive, so the cursor cell needs `+ 1`. Leaving
    // it out let a redraw strand the character under the cursor.
    currentLine.eraseRange(0, _cursorX.clamp(0, viewWidth) + 1, CursorStyle());
  }

  /// Erases the line at the current cursor position.
  void eraseLine() {
    currentLine.isWrapped = false;
    currentLine.eraseRange(0, viewWidth, CursorStyle());
  }

  /// Erases [count] cells starting at the cursor position.
  void eraseChars(int count) {
    final start = cursorX;
    currentLine.eraseRange(start, start + count, CursorStyle());
  }

  /// Scrolls the viewport down by [lines] rows within the scrolling margins,
  /// filling the vacated rows with empty lines.
  void scrollDown(int lines) {
    for (var i = absoluteMarginBottom; i >= absoluteMarginTop; i--) {
      if (i >= absoluteMarginTop + lines) {
        this.lines[i] = this.lines[i - lines];
      } else {
        this.lines[i] = _newEmptyLine();
      }
    }
  }

  /// Scrolls the viewport up by [lines] rows within the scrolling margins,
  /// filling the vacated rows with empty lines.
  void scrollUp(int lines) {
    for (var i = absoluteMarginTop; i <= absoluteMarginBottom; i++) {
      if (i <= absoluteMarginBottom - lines) {
        this.lines[i] = this.lines[i + lines];
      } else {
        this.lines[i] = _newEmptyLine();
      }
    }
  }

  /// https://vt100.net/docs/vt100-ug/chapter3.html#IND IND – Index
  ///
  /// ESC D
  ///
  /// [index] causes the active position to move downward one line without
  /// changing the column position. If the active position is at the bottom
  /// margin, a scroll up is performed.
  void index() {
    if (isInVerticalMargin) {
      if (_cursorY == _marginBottom) {
        if (marginTop == 0 && !isAltBuffer) {
          lines.insert(absoluteMarginBottom + 1, _newEmptyLine());
        } else {
          scrollUp(1);
        }
      } else {
        moveCursorY(1);
      }
      return;
    }

    // the cursor is not in the scrollable region
    if (_cursorY >= viewHeight - 1) {
      // we are at the bottom
      if (isAltBuffer) {
        scrollUp(1);
      } else {
        lines.push(_newEmptyLine());
      }
    } else {
      // there're still lines so we simply move cursor down.
      moveCursorY(1);
    }
  }

  /// Line feed: performs [index] and, in line-feed mode, returns the cursor
  /// to column 0.
  void lineFeed() {
    index();
    if (terminal.lineFeedMode) {
      setCursorX(0);
    }
  }

  /// https://terminalguide.namepad.de/seq/a_esc_cm/
  void reverseIndex() {
    if (isInVerticalMargin) {
      if (_cursorY == _marginTop) {
        scrollDown(1);
      } else {
        moveCursorY(-1);
      }
    } else {
      moveCursorY(-1);
    }
  }

  /// Moves the cursor forward one column, allowing it to rest on the column
  /// just past the right margin (used for auto-wrap detection).
  void cursorGoForward() {
    _cursorX = min(_cursorX + 1, viewWidth);
  }

  /// Sets the cursor column to [cursorX], clamped to the viewport width.
  void setCursorX(int cursorX) {
    _cursorX = cursorX.clamp(0, viewWidth - 1);
  }

  /// Sets the cursor row to [cursorY], clamped to the viewport height.
  void setCursorY(int cursorY) {
    _cursorY = cursorY.clamp(0, viewHeight - 1);
  }

  /// Moves the cursor [offset] columns relative to its current position.
  void moveCursorX(int offset) {
    setCursorX(_cursorX + offset);
  }

  /// Moves the cursor [offset] rows relative to its current position.
  void moveCursorY(int offset) {
    setCursorY(_cursorY + offset);
  }

  /// Moves the cursor to ([cursorX], [cursorY]); when origin mode is active,
  /// [cursorY] is relative to the top margin.
  void setCursor(int cursorX, int cursorY) {
    var maxCursorY = viewHeight - 1;

    if (terminal.originMode) {
      cursorY += _marginTop;
      maxCursorY = _marginBottom;
    }

    _cursorX = cursorX.clamp(0, viewWidth - 1);
    _cursorY = cursorY.clamp(0, maxCursorY);
  }

  /// Moves the cursor by ([offsetX], [offsetY]) relative to its current
  /// position.
  void moveCursor(int offsetX, int offsetY) {
    final cursorX = _cursorX + offsetX;
    final cursorY = _cursorY + offsetY;
    setCursor(cursorX, cursorY);
  }

  /// Save cursor position, charmap and text attributes.
  void saveCursor() {
    _savedCursorX = _cursorX;
    _savedCursorY = _cursorY;
    final cursor = terminal.cursor;
    _savedCursorStyle = cursor.copy();
    charset.save();
  }

  /// Restore cursor position, charmap and text attributes.
  void restoreCursor() {
    _cursorX = _savedCursorX.clamp(0, viewWidth - 1);
    _cursorY = _savedCursorY.clamp(0, viewHeight - 1);
    terminal.cursor.foreground = _savedCursorStyle.foreground;
    terminal.cursor.background = _savedCursorStyle.background;
    terminal.cursor.attrs = _savedCursorStyle.attrs;
    terminal.cursor.setUnderlineStyle(_savedCursorStyle.underlineStyle);
    terminal.cursor.underlineColor = _savedCursorStyle.underlineColor;
    terminal.cursor.hyperlinkId = _savedCursorStyle.hyperlinkId;
    charset.restore();
  }

  /// Sets the vertical scrolling margin to [top] and [bottom].
  /// Both values must be between 0 and [viewHeight] - 1.
  void setVerticalMargins(int top, int bottom) {
    _marginTop = top.clamp(0, viewHeight - 1);
    _marginBottom = bottom.clamp(0, viewHeight - 1);

    _marginTop = min(_marginTop, _marginBottom);
    _marginBottom = max(_marginTop, _marginBottom);
  }

  /// Whether the cursor is inside the vertical scrolling margins.
  bool get isInVerticalMargin {
    return _cursorY >= _marginTop && _cursorY <= _marginBottom;
  }

  /// Resets the scrolling margins to cover the full viewport.
  void resetVerticalMargins() {
    setVerticalMargins(0, viewHeight - 1);
  }

  /// Deletes [count] cells starting at the cursor (DCH).
  void deleteChars(int count) {
    final start = cursorX;
    count = min(count, viewWidth - start);
    currentLine.removeCells(start, count, terminal.cursor);
  }

  /// Remove all lines above the top of the viewport.
  void clearScrollback() {
    if (height <= viewHeight) {
      return;
    }

    lines.trimStart(scrollBack);
  }

  /// Clears the viewport and scrollback buffer. Then fill with empty lines.
  void clear() {
    lines.clear();
    for (int i = 0; i < viewHeight; i++) {
      lines.push(_newEmptyLine());
    }
  }

  /// Inserts [count] blank cells at the cursor (ICH).
  void insertBlankChars(int count) {
    currentLine.insertCells(cursorX, count, terminal.cursor);
  }

  /// Inserts [count] empty lines at the cursor row (IL), shifting lines
  /// below down within the scrolling region.
  void insertLines(int count) {
    if (!isInVerticalMargin) {
      return;
    }

    setCursorX(0);

    // Number of lines from the cursor to the bottom of the scrollable region
    // including the cursor itself.
    final linesBelow = absoluteMarginBottom - absoluteCursorY + 1;

    // Number of empty lines to insert.
    final linesToInsert = min(count, linesBelow);

    // Number of lines to move up.
    final linesToMove = linesBelow - linesToInsert;

    for (var i = 0; i < linesToMove; i++) {
      final index = absoluteMarginBottom - i;
      lines[index] = lines.swap(index - linesToInsert, _newEmptyLine());
    }

    for (var i = linesToMove; i < linesToInsert; i++) {
      lines[absoluteCursorY + i] = _newEmptyLine();
    }
  }

  /// Remove [count] lines starting at the current cursor position. Lines below
  /// the removed lines are shifted up. This only affects the scrollable region.
  /// Lines outside the scrollable region are not affected.
  void deleteLines(int count) {
    if (!isInVerticalMargin) {
      return;
    }

    setCursorX(0);

    count = min(count, absoluteMarginBottom - absoluteCursorY + 1);

    final linesToMove = absoluteMarginBottom - absoluteCursorY + 1 - count;

    for (var i = 0; i < linesToMove; i++) {
      final index = absoluteCursorY + i;
      lines[index] = lines[index + count];
    }

    for (var i = 0; i < count; i++) {
      lines[absoluteMarginBottom - i] = _newEmptyLine();
    }
  }

  /// Resizes the buffer from ([oldWidth], [oldHeight]) to ([newWidth],
  /// [newHeight]). When reflow is enabled (and this is not the alternate
  /// buffer) lines are re-wrapped to the new width; otherwise lines keep
  /// their original wrapping and are merely resized.
  void resize(int oldWidth, int oldHeight, int newWidth, int newHeight) {
    // 1. Adjust the height.
    if (newHeight > oldHeight) {
      // Grow larger
      for (var i = 0; i < newHeight - oldHeight; i++) {
        if (newHeight > lines.length) {
          lines.push(_newEmptyLine(newWidth));
        } else {
          _cursorY++;
        }
      }
    } else {
      // Shrink smaller
      for (var i = 0; i < oldHeight - newHeight; i++) {
        if (_cursorY > newHeight - 1) {
          _cursorY--;
        } else {
          lines.pop();
        }
      }
    }

    // Ensure cursor is within the screen.
    _cursorX = _cursorX.clamp(0, newWidth - 1);
    _cursorY = _cursorY.clamp(0, newHeight - 1);

    // 2. Adjust the width.
    if (newWidth != oldWidth) {
      if (terminal.reflowEnabled && !isAltBuffer) {
        final reflowResult = reflow(lines, oldWidth, newWidth);

        while (reflowResult.length < newHeight) {
          reflowResult.add(_newEmptyLine(newWidth));
        }

        lines.replaceWith(reflowResult);

        // Ensure the buffer has at least newHeight lines after reflow.
        while (lines.length < newHeight) {
          lines.push(_newEmptyLine(newWidth));
        }
      } else {
        lines.forEach((item) => item.resize(newWidth));
      }
    }
  }

  /// Create a new [CellAnchor] at the specified [x] and [y] coordinates.
  CellAnchor createAnchor(int x, int y) {
    return lines[y].createAnchor(x);
  }

  /// Creates a new [CellAnchor] at the position of [CellOffset.x] and
  /// [CellOffset.y].
  CellAnchor createAnchorFromOffset(CellOffset offset) {
    return lines[offset.y].createAnchor(offset.x);
  }

  /// Create a new [CellAnchor] at the current cursor position.
  CellAnchor createAnchorFromCursor() {
    return createAnchor(cursorX, absoluteCursorY);
  }

  /// Create a new empty [BufferLine] with the current [viewWidth] if [width]
  /// is not specified.
  BufferLine _newEmptyLine([int? width]) {
    final line = BufferLine(width ?? viewWidth);
    return line;
  }

  /// Default characters that break selection when calling
  /// [getWordBoundary].
  static final defaultWordSeparators = <int>{
    0,
    r' '.codeUnitAt(0),
    r'.'.codeUnitAt(0),
    r':'.codeUnitAt(0),
    r'-'.codeUnitAt(0),
    r'\'.codeUnitAt(0),
    r'"'.codeUnitAt(0),
    r'*'.codeUnitAt(0),
    r'+'.codeUnitAt(0),
    r'/'.codeUnitAt(0),
  };

  /// Returns the word boundary range containing [position], or null if the
  /// position is not inside a word. Word breaks are determined by
  /// [wordSeparators] (or [defaultWordSeparators]).
  BufferRangeLine? getWordBoundary(CellOffset position) {
    var separators = wordSeparators ?? defaultWordSeparators;
    if (position.y >= lines.length) {
      return null;
    }

    var line = lines[position.y];
    var start = position.x;
    var end = position.x;

    do {
      if (start == 0) {
        break;
      }
      final char = line.getCodePoint(start - 1);
      if (separators.contains(char)) {
        break;
      }
      start--;
    } while (true);

    do {
      if (end >= viewWidth) {
        break;
      }
      final char = line.getCodePoint(end);
      if (separators.contains(char)) {
        break;
      }
      end++;
    } while (true);

    if (start == end) {
      return null;
    }

    return BufferRangeLine(
      CellOffset(start, position.y),
      CellOffset(end, position.y),
    );
  }

  /// Get the plain text content of the buffer including the scrollback.
  /// Accepts an optional [range] to get a specific part of the buffer.
  String getText([BufferRange? range]) {
    range ??= BufferRangeLine(
      CellOffset(0, 0),
      CellOffset(viewWidth - 1, height - 1),
    );

    range = range.normalized;

    final builder = StringBuffer();

    for (var segment in range.toSegments()) {
      if (segment.line < 0 || segment.line >= height) {
        continue;
      }
      final line = lines[segment.line];
      if (!(segment.line == range.begin.y ||
          segment.line == 0 ||
          line.isWrapped)) {
        builder.write("\n");
      }
      builder.write(line.getText(segment.start, segment.end));
    }

    return builder.toString();
  }

  /// Returns a debug representation of the buffer.
  @override
  String toString() {
    final builder = StringBuffer();
    final lineNumberLength = lines.length.toString().length;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];

      builder.write('${i.toString().padLeft(lineNumberLength)}: |${lines[i]}|');

      if (line.isWrapped) {
        builder.write(' (⏎)');
      }

      builder.write('\n');
    }

    return builder.toString();
  }
}
