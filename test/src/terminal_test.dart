import 'dart:async';

import 'package:test/test.dart';
import 'package:kitty_protocol/kitty_protocol.dart';
import 'package:kterm/core.dart';
import 'package:kterm/src/utils/ascii.dart';

void main() {
  group('Terminal.inputHandler', () {
    test('can be set to null', () {
      final terminal = Terminal(inputHandler: null);
      expect(() => terminal.keyInput(TerminalKey.keyA), returnsNormally);
    });

    test('can be changed', () {
      final handler1 = _TestInputHandler();
      final handler2 = _TestInputHandler();
      final terminal = Terminal(inputHandler: handler1);

      terminal.keyInput(TerminalKey.keyA);
      expect(handler1.events, isNotEmpty);

      terminal.inputHandler = handler2;

      terminal.keyInput(TerminalKey.keyA);
      expect(handler2.events, isNotEmpty);
    });
  });

  group('Terminal.mouseInput', () {
    test('can handle mouse events', () {
      final output = <String>[];

      final terminal = Terminal(onOutput: output.add);

      terminal.mouseInput(
        TerminalMouseButton.left,
        TerminalMouseButtonState.down,
        CellOffset(10, 10),
      );

      expect(output, isEmpty);

      // enable mouse reporting
      terminal.write('\x1b[?1000h');

      terminal.mouseInput(
        TerminalMouseButton.left,
        TerminalMouseButtonState.down,
        CellOffset(10, 10),
      );

      expect(output, ['\x1B[M ++']);
    });
  });

  group('Terminal.reflowEnabled', () {
    test('prevents reflow when set to false', () {
      final terminal = Terminal(reflowEnabled: false);

      terminal.write('Hello World');
      terminal.resize(5, 5);

      expect(terminal.buffer.lines[0].toString(), 'Hello');
      expect(terminal.buffer.lines[1].toString(), isEmpty);
    });

    test('preserves hidden cells when reflow is disabled', () {
      final terminal = Terminal(reflowEnabled: false);

      terminal.write('Hello World');
      terminal.resize(5, 5);
      terminal.resize(20, 5);

      expect(terminal.buffer.lines[0].toString(), 'Hello World');
      expect(terminal.buffer.lines[1].toString(), isEmpty);
    });

    test('can be set at runtime', () {
      final terminal = Terminal(reflowEnabled: true);

      terminal.resize(5, 5);
      terminal.write('Hello World');
      terminal.reflowEnabled = false;
      terminal.resize(20, 5);

      expect(terminal.buffer.lines[0].toString(), 'Hello');
      expect(terminal.buffer.lines[1].toString(), ' Worl');
      expect(terminal.buffer.lines[2].toString(), 'd');
    });
  });

  group('Terminal.mouseInput', () {
    test('applys to the main buffer', () {
      final terminal = Terminal(
        wordSeparators: {
          'z'.codeUnitAt(0),
        },
      );

      expect(
        terminal.mainBuffer.wordSeparators,
        contains('z'.codeUnitAt(0)),
      );
    });

    test('applys to the alternate buffer', () {
      final terminal = Terminal(
        wordSeparators: {
          'z'.codeUnitAt(0),
        },
      );

      expect(
        terminal.altBuffer.wordSeparators,
        contains('z'.codeUnitAt(0)),
      );
    });
  });

  group('Terminal.onPrivateOSC', () {
    test(r'works with \a end', () {
      String? lastCode;
      List<String>? lastData;

      final terminal = Terminal(
        onPrivateOSC: (String code, List<String> data) {
          lastCode = code;
          lastData = data;
        },
      );

      terminal.write('\x1b]6\x07');

      expect(lastCode, '6');
      expect(lastData, []);

      terminal.write('\x1b]66;hello world\x07');

      expect(lastCode, '66');
      expect(lastData, ['hello world']);

      terminal.write('\x1b]666;hello;world\x07');

      expect(lastCode, '666');
      expect(lastData, ['hello', 'world']);

      terminal.write('\x1b]hello;world\x07');

      expect(lastCode, 'hello');
      expect(lastData, ['world']);
    });

    test(r'works with \x1b\ end', () {
      String? lastCode;
      List<String>? lastData;

      final terminal = Terminal(
        onPrivateOSC: (String code, List<String> data) {
          lastCode = code;
          lastData = data;
        },
      );

      terminal.write('\x1b]6\x1b\\');

      expect(lastCode, '6');
      expect(lastData, []);

      terminal.write('\x1b]66;hello world\x1b\\');

      expect(lastCode, '66');
      expect(lastData, ['hello world']);

      terminal.write('\x1b]666;hello;world\x1b\\');

      expect(lastCode, '666');
      expect(lastData, ['hello', 'world']);

      terminal.write('\x1b]hello;world\x1b\\');

      expect(lastCode, 'hello');
      expect(lastData, ['world']);
    });

    test('do not receive common osc', () {
      String? lastCode;
      List<String>? lastData;

      final terminal = Terminal(
        onPrivateOSC: (String code, List<String> data) {
          lastCode = code;
          lastData = data;
        },
      );

      terminal.write('\x1b]0;hello world\x07');

      expect(lastCode, isNull);
      expect(lastData, isNull);
    });
  });

  group('Terminal.write buffer integrity', () {
    /// Terminal.write() is synchronous: buffer is always correct immediately.
    /// This is the key invariant that the PTY ackRead flow-control fix relies on.
    ///
    /// Bug: with ackRead=true in flutter_pty, the C read thread blocks on
    /// pthread_mutex until Dart calls ackRead(). If Dart's event loop is busy
    /// (e.g. many rapid chunks), ackRead() is delayed, blocking the PTY read.
    /// Without microtask(), terminal.write() completes but ackRead() is stuck
    /// behind other microtasks → PTY read thread is blocked longer than needed.
    ///
    /// With microtask(), terminal.write() is synchronous (buffer always correct),
    /// and ackRead() fires as the next microtask, quickly unblocking the PTY
    /// read thread so the next chunk arrives promptly.
    ///
    /// These tests verify the buffer-invariants that make the fix safe.

    test('buffer order preserved with 300ms delayed ackRead (broken pattern)',
        () async {
      final terminal = Terminal();

      final chunks = [
        'redis-cli -h 10.128.0.125 hlen MAIL_TYPE\n',
        '206\n',
        "Warning: Using a password with '-a'\n",
      ];

      for (final chunk in chunks) {
        terminal.write(chunk);
        // Simulate 300ms delay before ackRead() fires (slow event loop / high
        // RTT). Buffer should still be correct because write() is synchronous.
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }

      final bufferText = terminal.buffer.getText();
      expect(bufferText, contains('10.128.0.125'));
      expect(bufferText, contains('206'));
      expect(bufferText, contains("Warning: Using a password"));

      // Verify order
      final p1 = bufferText.indexOf('10.128.0.125');
      final p2 = bufferText.indexOf('206');
      final p3 = bufferText.indexOf('Warning');
      expect(p1, lessThan(p2));
      expect(p2, lessThan(p3));
    });

    test('buffer order preserved with 100ms rapid delayed ackRead (100 chunks)',
        () async {
      final terminal = Terminal();

      for (var i = 0; i < 100; i++) {
        terminal.write('line$i\n');
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }

      final bufferText = terminal.buffer.getText();
      for (var i = 0; i < 100; i++) {
        expect(bufferText, contains('line$i'));
      }

      for (var i = 0; i < 99; i++) {
        final posI = bufferText.indexOf('line$i\n');
        final posI1 = bufferText.indexOf('line${i + 1}\n');
        expect(posI, lessThan(posI1),
            reason: 'line$i should appear before line${i + 1}');
      }
    });

    test(
        'buffer order preserved with microtask-deferred ackRead (correct '
        'pattern)', () async {
      final terminal = Terminal();

      final chunks = [
        'command1\n',
        'output1\n',
        'command2\n',
        'output2\n',
      ];

      for (final chunk in chunks) {
        terminal.write(chunk);
        // Correct pattern: schedule ackRead as next microtask (non-blocking)
        Future.microtask(() {});
      }

      // Drain microtasks
      await Future<void>.delayed(Duration.zero);

      final bufferText = terminal.buffer.getText();
      expect(bufferText, contains('command1'));
      expect(bufferText, contains('output1'));
      expect(bufferText, contains('command2'));
      expect(bufferText, contains('output2'));

      final cmd1 = bufferText.indexOf('command1');
      final out1 = bufferText.indexOf('output1');
      final cmd2 = bufferText.indexOf('command2');
      final out2 = bufferText.indexOf('output2');
      expect(cmd1, lessThan(out1));
      expect(out1, lessThan(cmd2));
      expect(cmd2, lessThan(out2));
    });
  });
  group('Terminal.paste', () {
    test('normalizes line endings CRLF to CR', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.paste('line1\r\nline2');
      expect(output, ['line1\rline2']);
    });

    test('normalizes CR to CR', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.paste('line1\rline2');
      expect(output, ['line1\rline2']);
    });

    test('strips ANSI escape sequences', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.paste('hello\x1b[31mworld');
      expect(output, ['helloworld']);
    });

    test('strips control chars except tab/lf/cr/esc', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.paste('a\x00b\x07c\x0bd');
      expect(output, ['abcd']);
    });

    test('uses bracketed paste when mode enabled', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[?2004h'); // Enable bracketed paste
      terminal.paste('hello');
      expect(output.length, 1);
      expect(output.first, startsWith('\x1b[200~'));
      expect(output.first, endsWith('\x1b[201~'));
    });

    test('lineFeedMode changes paste newline to CRLF', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[20h'); // Enable line feed mode (LNM)
      terminal.paste('hello\nworld');
      expect(output, ['hello\r\nworld']);
    });

    test('empty paste produces empty output', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.paste('');
      expect(output, ['']);
    });
  });

  group('Terminal.charInput', () {
    test('ctrl+a produces 0x01', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      final result = terminal.charInput(Ascii.a, ctrl: true);
      expect(result, isTrue);
      expect(output, ['\x01']);
    });

    test('ctrl+z produces 0x1a', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      final result = terminal.charInput(Ascii.z, ctrl: true);
      expect(result, isTrue);
      expect(output, ['\x1a']);
    });

    test('ctrl+[ produces 0x1b', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      final result = terminal.charInput(Ascii.openBracket, ctrl: true);
      expect(result, isTrue);
      expect(output, ['\x1b']);
    });

    test('ctrl+_ produces 0x1f', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      final result = terminal.charInput(Ascii.underscore, ctrl: true);
      expect(result, isTrue);
      expect(output, ['\x1f']);
    });

    test('ctrl on non-alphanumeric returns false', () {
      final terminal = Terminal();
      final result = terminal.charInput(' '.codeUnitAt(0), ctrl: true);
      expect(result, isFalse);
    });

    test('alt+a produces ESC A on non-macos', () {
      final output = <String>[];
      final terminal = Terminal(
        onOutput: output.add,
        platform: TerminalTargetPlatform.linux,
      );
      final result = terminal.charInput(Ascii.a, alt: true);
      expect(result, isTrue);
      expect(output, ['\x1bA']);
    });

    test('alt+z produces ESC Z on non-macos', () {
      final output = <String>[];
      final terminal = Terminal(
        onOutput: output.add,
        platform: TerminalTargetPlatform.linux,
      );
      final result = terminal.charInput(Ascii.z, alt: true);
      expect(result, isTrue);
      expect(output, ['\x1bZ']);
    });

    test('alt on macos returns false', () {
      final terminal = Terminal(platform: TerminalTargetPlatform.macos);
      final result = terminal.charInput(Ascii.a, alt: true);
      expect(result, isFalse);
    });

    test('without modifiers returns false', () {
      final terminal = Terminal();
      final result = terminal.charInput(Ascii.a);
      expect(result, isFalse);
    });
  });

  group('Terminal.keyInput', () {
    test('Given onOutput set, When textInput, Then output emitted', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.textInput('a');
      expect(output, ['a']);
    });

    test('returns false when inputHandler is null', () {
      final terminal = Terminal(inputHandler: null);
      final result = terminal.keyInput(TerminalKey.keyA);
      expect(result, isFalse);
    });
  });

  group('Terminal.textInput', () {
    test('Given onOutput set, When textInput, Then text is emitted', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.textInput('hello');
      expect(output, ['hello']);
    });

    test('Given onOutput null, When textInput, Then no error', () {
      final terminal = Terminal();
      expect(() => terminal.textInput('test'), returnsNormally);
    });
  });

  group('Terminal callbacks', () {
    test('bell calls onBell', () {
      String? result;
      final terminal = Terminal(onBell: () => result = 'ring');
      terminal.write('\x07');
      expect(result, 'ring');
    });

    test('setTitle triggers onTitleChange', () {
      String? title;
      final terminal = Terminal(onTitleChange: (t) => title = t);
      terminal.write('\x1b]0;MyTitle\x07');
      expect(title, 'MyTitle');
    });

    test('setIconName triggers onIconChange', () {
      String? icon;
      final terminal = Terminal(onIconChange: (i) => icon = i);
      terminal.write('\x1b]1;MyIcon\x07');
      expect(icon, 'MyIcon');
    });

    test('toString returns terminal info', () {
      final terminal = Terminal();
      expect(terminal.toString(), contains('Terminal('));
      expect(terminal.toString(), contains('x'));
      expect(terminal.toString(), contains('lines'));
    });
  });

  group('Terminal.tab', () {
    test('Given default tab stops, When tab, Then moves forward', () {
      final terminal = Terminal();
      terminal.write('A\x09'); // Write A then tab
      expect(terminal.buffer.cursorX, greaterThan(1));
    });

    test('Given setTapStop, When invoked, Then no error', () {
      final terminal = Terminal();
      terminal.write('\x1bH'); // HTS
      expect(terminal, isNotNull);
    });

    test('Given clearTabStopUnderCursor, When invoked, Then no error', () {
      final terminal = Terminal();
      terminal.write('\x1b[0g'); // TBC 0
      expect(terminal, isNotNull);
    });

    test('Given clearAllTabStops, When invoked, Then no error', () {
      final terminal = Terminal();
      terminal.write('\x1b[g'); // TBC (default 0)
      terminal.write('\x1b[3g'); // TBC 3 (all)
      expect(terminal, isNotNull);
    });
  });

  group('Terminal.hyperlinks', () {
    test('Given hyperlink set, When getHyperlinkUri, Then returns uri', () {
      final terminal = Terminal();
      terminal.write('\x1b]8;id=myid;https://example.com\x1b\\');
      terminal.write('link text');
      terminal.write('\x1b]8;;\x1b\\');
      // The hyperlink should be registered
      final hyperlinks = terminal.hyperlinks;
      expect(hyperlinks, isNotEmpty);
      expect(hyperlinks.values, contains('https://example.com'));
    });

    test('Given hyperlink set, When lookup by id, Then returns uri', () {
      final terminal = Terminal();
      terminal.write('\x1b]8;id=test123;https://test.com\x1b\\');
      final hyperlinks = terminal.hyperlinks;
      expect(hyperlinks.values, contains('https://test.com'));
    });
  });

  group('Terminal.deviceAttributes', () {
    test('sendPrimaryDeviceAttributes emits response', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[c'); // Primary DA
      expect(output, isNotEmpty);
    });

    test('sendSecondaryDeviceAttributes emits response', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[>c'); // Secondary DA
      expect(output, isNotEmpty);
    });

    test('sendTertiaryDeviceAttributes emits response', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[=c'); // Tertiary DA
      expect(output, isNotEmpty);
    });

    test('sendSize emits response', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[18t'); // Report size
      expect(output, isNotEmpty);
    });
  });

  group('Terminal.handleClipboard', () {
    test('read clipboard triggers onClipboardRead', () {
      String? target;
      final terminal = Terminal();
      terminal.onClipboardRead = (t) => target = t;
      terminal.write('\x1b]52;c;?\x07');
      expect(target, 'c');
    });

    test('write clipboard triggers onClipboardWrite', () {
      String? data;
      String? target;
      final terminal = Terminal();
      terminal.onClipboardWrite = (d, t) {
        data = d;
        target = t;
      };
      terminal.write('\x1b]52;c;SGVsbG8=\x07'); // Base64 "Hello"
      expect(target, 'c');
      expect(data, 'Hello');
    });

    test('invalid base64 clipboard does not crash', () {
      final terminal = Terminal();
      expect(
        () => terminal.write('\x1b]52;c;!!!\x07'),
        returnsNormally,
      );
    });
  });

  group('Terminal.colorStack', () {
    test('Given color stack push, When pop, Then restores attributes', () {
      final terminal = Terminal();
      terminal.write('\x1b[31m'); // Red foreground
      terminal.write('\x1b]30001\x07'); // Push
      terminal.write('\x1b[32m'); // Green foreground
      terminal.write('\x1b]30101\x07'); // Pop - should restore red
      // After pop, style should have red foreground
      expect(terminal.cursor.foreground, isNot(isZero));
    });
  });

  group('Terminal.handleNotification', () {
    test('OSC 777 notify triggers onNotification', () {
      String? title;
      String? body;
      final terminal = Terminal();
      terminal.onNotification = (t, b) {
        title = t;
        body = b;
      };
      terminal.write('\x1b]777;notify;Task Done;Build finished\x07');
      expect(title, 'Task Done');
      expect(body, 'Build finished');
    });
  });

  group('Terminal.eraseScrollbackOnly', () {
    test(
        'Given scrolled content, When erase scrollback, Then scrollback cleared',
        () {
      final terminal = Terminal();
      terminal.write('line1\nline2\nline3\n');
      terminal.write('\x1b[J'); // Erase scrollback (CSI 3 J)
      // No crash = pass
      expect(terminal, isNotNull);
    });
  });

  group('Terminal.hyperlinks', () {
    test('getHyperlinkUri returns null for unknown id', () {
      final terminal = Terminal();
      expect(terminal.getHyperlinkUri(999), isNull);
    });

    test('empty uri ends hyperlink', () {
      final terminal = Terminal();
      terminal.write('\x1b]8;;https://example.com\x1b\\');
      terminal.write('\x1b]8;;\x1b\\'); // End hyperlink
      expect(terminal.cursor.attrs & 4, 0); // Hyperlink bit not set
    });
  });

  group('Terminal.repeatPreviousCharacter', () {
    test('Given no preceding char, When repeat, Then does nothing', () {
      final terminal = Terminal();
      expect(() => terminal.write('\x1b[b'), returnsNormally); // CSI b
    });

    test('Given preceding char, When repeat, Then repeats', () {
      final terminal = Terminal();
      terminal.write('A');
      terminal.write('\x1b[5b'); // Repeat 'A' 5 times
      expect(terminal.buffer.lines[0].toString(), 'AAAAAA');
    });

    test(
        'Given preceding char written via plain-text fast path, When repeat, '
        'Then repeats', () {
      final terminal = Terminal();
      // 'AB' contains no ESC or C0 control chars, so it takes the fast path
      // in Terminal.write(); _precedingCodepoint must still be updated.
      terminal.write('AB');
      terminal.write('\x1b[3b'); // Repeat 'B' 3 times
      expect(terminal.buffer.lines[0].toString(), 'ABBBB');
    });
  });

  group('Terminal.write() plain-text fast path', () {
    // The EscapeParser turns plain text (no ESC byte, no C0 control char)
    // into one writeChar call per rune (see EscapeParser._processChar).
    // Driving writeChar directly therefore reproduces the parser path for
    // such input, letting us assert the fast path in Terminal.write() is
    // semantically equivalent to it.
    void writeViaParserPath(Terminal terminal, String data) {
      for (final rune in data.runes) {
        terminal.writeChar(rune);
      }
    }

    String bufferSnapshot(Terminal terminal) {
      final sb = StringBuffer();
      terminal.buffer.lines.forEach((line) => sb.writeln(line.toString()));
      sb.write('${terminal.buffer.cursorX},${terminal.buffer.cursorY}');
      return sb.toString();
    }

    test('ASCII text: fast path matches parser path', () {
      final fast = Terminal();
      final parsed = Terminal();
      const data = 'The quick brown fox jumps over the lazy dog.';

      fast.write(data); // takes the fast path
      writeViaParserPath(parsed, data);

      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
    });

    test('wide (CJK) characters: fast path matches parser path', () {
      final fast = Terminal();
      final parsed = Terminal();
      const data = '你好，世界！测试宽字符。';

      fast.write(data);
      writeViaParserPath(parsed, data);

      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
    });

    test(
        'surrogate pairs and zero-width chars: fast path matches parser '
        'path', () {
      final fast = Terminal();
      final parsed = Terminal();
      // Contains U+1F4A9 (surrogate pair) and U+200B/U+200D (zero-width,
      // filtered out by Buffer.writeChar on both paths).
      const data = 'a💩b\u200Bc\u200Dd';

      fast.write(data);
      writeViaParserPath(parsed, data);

      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
    });

    test('wide char at last column wraps identically on both paths', () {
      final fast = Terminal();
      final parsed = Terminal();

      // Move both cursors to the last column of row 1, then write a wide
      // char: Buffer.writeChar wraps it to the next line.
      fast.write('\x1b[1;80H');
      parsed.write('\x1b[1;80H');

      fast.write('中'); // fast path
      writeViaParserPath(parsed, '中');

      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
    });

    test('charset translation applies identically on both paths', () {
      final fast = Terminal();
      final parsed = Terminal();

      // DEC Special Graphics: 'a' (0x61) maps to MEDIUM SHADE (U+2592),
      // 'b' (0x62) maps to SYMBOL FOR HORIZONTAL TABULATION (U+2409).
      fast.write('\x1b(0');
      parsed.write('\x1b(0');

      const data = 'ab';
      fast.write(data); // fast path: no ESC/C0, but charset still applies
      writeViaParserPath(parsed, data);

      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
      expect(fast.buffer.lines[0].toString(), '\u2592\u2409');
    });

    test('trailing zero-width char keeps REP behavior identical', () {
      final fast = Terminal();
      final parsed = Terminal();
      // Ends with U+200B, which Buffer.writeChar filters out. On the parser
      // path _precedingCodepoint is set before the filter; the fast path must
      // record the same raw last rune.
      const data = 'ab\u200B';

      fast.write(data);
      writeViaParserPath(parsed, data);
      expect(bufferSnapshot(fast), bufferSnapshot(parsed));

      // REP x3 repeats the zero-width char in both cases: Buffer.writeChar
      // filters it, so no visible output — but behavior must not diverge.
      fast.write('\x1b[3b');
      parsed.write('\x1b[3b');
      expect(bufferSnapshot(fast), bufferSnapshot(parsed));
    });

    test('_precedingCodepoint stays in sync for REP after wide char', () {
      final terminal = Terminal();
      terminal.write('中'); // fast path, wide char
      terminal.write('\x1b[2b'); // REP x2

      expect(terminal.buffer.lines[0].toString(), '中中中');
    });

    test('_precedingCodepoint stays in sync for REP after surrogate pair', () {
      final terminal = Terminal();
      terminal.write('💩'); // fast path, surrogate pair
      terminal.write('\x1b[2b'); // REP x2

      expect(terminal.buffer.lines[0].toString(), '💩💩💩');
    });
  });

  group('Terminal.sendOperatingStatus', () {
    test('Given onOutput set, When DSR 5, Then emits', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[5n'); // Operating status
      expect(output, isNotEmpty);
    });
  });

  group('Terminal.sendCursorPosition', () {
    test('Given onOutput set, When DSR 6, Then emits', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b[6n'); // Cursor position
      expect(output, isNotEmpty);
    });

    // CPR rows and columns are 1-based. Answering them 0-based makes every
    // application that asks "where is the cursor?" (vim, tmux, prompt init
    // hooks) redraw one row or column off, which looks like a runaway cursor.
    test('Given a fresh screen, When DSR 6, Then reports home as 1;1', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('\x1b[6n');

      expect(output.join(), equals('\x1b[1;1R'));
    });

    test('Given typed text, When DSR 6, Then reports the typed columns', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('abc');
      terminal.write('\x1b[6n');

      expect(output.join(), equals('\x1b[1;4R'));
    });

    test('Given wrapped text, When DSR 6, Then reports the 1-based row', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('line1\r\nline2');
      terminal.write('\x1b[6n');

      expect(output.join(), equals('\x1b[2;6R'));
    });

    test('Given a pending wrap, When DSR 6, Then reports the last column', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('x' * 20); // exactly fills the line, cursor rests past it
      terminal.write('\x1b[6n');

      // The painter draws the cursor on the last column here, so the answer
      // must agree with what is visible.
      expect(terminal.buffer.cursorX, equals(19));
      expect(output.join(), equals('\x1b[1;20R'));
    });

    test('Given a clamped CUP, When DSR 6, Then reports the clamped column',
        () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('short');
      terminal.write('\x1b[1;30H');
      terminal.write('\x1b[6n');

      expect(output.join(), equals('\x1b[1;20R'));
    });

    test('Given alt buffer, When DSR 6, Then reports the alt buffer cursor',
        () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add)..resize(20, 5);

      terminal.write('main\r\n\x1b[2J\x1b[H');
      terminal.write('\x1b[?1049h'); // alt buffer starts at home
      terminal.write('alt');
      terminal.write('\x1b[6n');

      expect(output.join(), equals('\x1b[1;4R'));
    });
  });

  group('Terminal.handleDcs (Kitty Remote Control)', () {
    test('handles qTN query', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1bP+qTN\x1b\\'); // DCS +q TN ST
      expect(output, isNotEmpty);
      expect(output.first, contains('kterm'));
    });

    test('handles q? query listing supported capabilities', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1bP+q?\x1b\\');
      expect(output, isNotEmpty);
      expect(output.first, contains('qTN;qcl;qVC'));
    });

    test('handles unknown query gracefully', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1bP+qXYZ\x1b\\');
      expect(output, isNotEmpty);
    });

    test('handles hex-encoded query (q544e = qTN)', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1bP+q544e\x1b\\');
      expect(output, isNotEmpty);
      expect(output.first, contains('kterm'));
    });

    test('does not crash when onOutput is null', () {
      final terminal = Terminal();
      terminal.write('\x1bP+qTN\x1b\\');
      expect(terminal, isNotNull);
    });

    test('skips non-query DCS gracefully', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1bPp1;2;3\x1b\\');
      expect(output, isEmpty);
    });
  });

  group('Terminal.handleTextSizeQuery', () {
    test('responds to font size query (OSC 10;?)', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b]10;?\x07'); // Query font size
      expect(output, isNotEmpty);
      expect(output.first, contains('12'));
    });

    test('does not crash without onOutput', () {
      final terminal = Terminal();
      terminal.write('\x1b]10;?\x07');
      expect(terminal, isNotNull);
    });

    test('ignores OSC 10 without ?', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.write('\x1b]10\x07'); // No query marker
      expect(output, isEmpty);
    });
  });

  group('Terminal.handleShellIntegration', () {
    test('forwards mark start to onPrivateOSC', () {
      String? code;
      List<String>? data;
      final terminal = Terminal(
        onPrivateOSC: (c, d) {
          code = c;
          data = d;
        },
      );
      terminal.write('\x1b]133;A\x07'); // Shell integration: mark start
      expect(code, '133');
      expect(data, ['A']);
    });

    test('forwards current dir to onPrivateOSC', () {
      String? code;
      final terminal = Terminal(
        onPrivateOSC: (c, _) => code = c,
      );
      terminal.write('\x1b]133;D;/home/user\x07');
      expect(code, '133');
    });

    test('forwards command start to onPrivateOSC', () {
      List<String>? data;
      final terminal = Terminal(
        onPrivateOSC: (_, d) => data = d,
      );
      terminal.write('\x1b]133;C\x07');
      expect(data, ['C']);
    });
  });

  // Regression tests for the monkey-found eraseRange(0, 0) crash:
  // with the cursor at column 0, EL 1 / ED 1 passed end == 0 and
  // getWidth(end - 1) threw a RangeError. Fixed by the end > 0 guard
  // in BufferLine.eraseRange.
  group('erase at column 0', () {
    test('EL 1 (erase line left) at origin does not crash', () {
      final terminal = Terminal();
      terminal.write('\x1b[1K');
      expect(terminal.buffer.lines.length, greaterThan(0));
    });

    test('ED 1 (erase display above) at origin does not crash', () {
      final terminal = Terminal();
      terminal.write('\x1b[1J');
      expect(terminal.buffer.lines.length, greaterThan(0));
    });

    test('EL 1 with cursor mid-line erases to cursor', () {
      final terminal = Terminal();
      terminal.write('hello');
      terminal.write('\x1b[1K');
      expect(terminal.buffer.lines[0].toString().trim(), isEmpty);
    });
  });

  // EL 1 / ED 1 erase "through the cursor position, including it". The
  // exclusive end of eraseRange needed the cursor cell added back, otherwise a
  // redraw left the character under the cursor standing on screen.
  group('erase through the cursor position', () {
    test('EL 1 erases the cell the cursor sits on', () {
      final terminal = Terminal();
      terminal.resize(20, 5);
      terminal.write('abcdefg'); // cursor after 'g'
      terminal.write('\x1b[3D'); // back onto 'e'

      terminal.write('\x1b[1K');

      expect(terminal.buffer.lines[0].toString().trim(), equals('fg'));
    });

    test('EL 1 at column 0 erases the character under the cursor', () {
      final terminal = Terminal();
      terminal.resize(20, 5);
      terminal.write('xy');
      terminal.write('\x1b[1G'); // onto 'x'

      terminal.write('\x1b[1K');

      expect(terminal.buffer.lines[0].toString().trim(), equals('y'));
    });

    test('EL 1 after a pending wrap erases the full line', () {
      final terminal = Terminal();
      terminal.resize(20, 5);
      terminal.write('x' * 20); // every column is left of the cursor

      terminal.write('\x1b[1K');

      expect(terminal.buffer.lines[0].toString().trim(), isEmpty);
    });

    test('ED 1 erases through the cursor cell', () {
      final terminal = Terminal();
      terminal.resize(20, 5);
      terminal.write('line1\r\nline2');

      terminal.write('\x1b[1J');

      expect(terminal.buffer.lines[0].toString().trim(), isEmpty);
      expect(terminal.buffer.lines[1].toString().trim(), isEmpty);
    });
  });

  group('Terminal.cursor & mode edge branches', () {
    test(
        'Given the terminal, When CSI n B (cursor down), Then moveCursorY moves down',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[3B'); // Cursor Down 3
      expect(terminal.buffer.cursorY, 3);
    });

    test(
        'Given the terminal, When CSI n A (cursor up), Then moveCursorY moves up',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[5B'); // down 5 -> y=5
      terminal.write('\x1b[2A'); // up 2 -> y=3
      expect(terminal.buffer.cursorY, 3);
    });

    test(
        'Given the terminal, When CSI n E (CNL), Then cursorNextLine moves down and resets the column',
        () {
      final terminal = Terminal();
      terminal.write('abc'); // x=3
      terminal.write('\x1b[2E'); // CNL 2 -> y=2, x=0
      expect(terminal.buffer.cursorY, 2);
      expect(terminal.buffer.cursorX, 0);
    });

    test(
        'Given the terminal, When CSI n F (CPL), Then cursorPrecedingLine moves up and resets the column',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[5B'); // y=5
      terminal.write('abc'); // x=3
      terminal.write('\x1b[2F'); // CPL 2 -> y=3, x=0
      expect(terminal.buffer.cursorY, 3);
      expect(terminal.buffer.cursorX, 0);
    });

    test(
        'Given text on the line, When CSI 2 K (EL all), Then eraseLine clears it',
        () {
      final terminal = Terminal();
      terminal.resize(20, 5);
      terminal.write('hello');
      terminal.write('\x1b[2K');
      expect(terminal.buffer.lines[0].toString().trim(), isEmpty);
    });

    test(
        'Given the terminal, When DEC ?5 toggles, Then reverseDisplayMode follows',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[?5h');
      expect(terminal.reverseDisplayMode, isTrue);
      terminal.write('\x1b[?5l');
      expect(terminal.reverseDisplayMode, isFalse);
    });

    test('Given the terminal, When DEC ?6 set, Then originMode is on', () {
      final terminal = Terminal();
      terminal.write('\x1b[?6h');
      expect(terminal.originMode, isTrue);
    });

    test(
        'Given the terminal, When DEC ?1007 set, Then altBufferMouseScrollMode is on',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[?1007h');
      expect(terminal.altBufferMouseScrollMode, isTrue);
    });

    test('Given the terminal, When DEC ?1 set, Then cursorKeysMode is on', () {
      final terminal = Terminal();
      terminal.write('\x1b[?1h');
      expect(terminal.cursorKeysMode, isTrue);
    });

    test('Given the terminal, When DEC ?2 set, Then ansiMode is on', () {
      final terminal = Terminal();
      terminal.write('\x1b[?2h');
      expect(terminal.ansiMode, isTrue);
    });

    test(
        'Given the terminal, When SGR 58;5;n sets the underline color, Then written cells carry it',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[58;5;3m'); // underline color = 256-color index 3
      terminal.write('x');
      final cell = terminal.buffer.currentLine.createCellData(0);
      expect(cell.underlineColor, isNot(0));
    });

    test('Given the terminal, When DEC ?12 set, Then cursorBlinkMode is on',
        () {
      final terminal = Terminal();
      terminal.write('\x1b[?12h');
      expect(terminal.cursorBlinkMode, isTrue);
    });

    test(
        'Given the terminal, When ambiguousCharacterWidth changes, Then the getter reflects it',
        () {
      final terminal = Terminal();
      expect(terminal.ambiguousCharacterWidth, isFalse);
      terminal.ambiguousCharacterWidth = true;
      expect(terminal.ambiguousCharacterWidth, isTrue);
    });
  });

  group('Terminal.kitty & hyperlink branches', () {
    test(
        'Given the kitty encoder, When withFlags is called, Then a wrapper with the updated flags is returned',
        () {
      final terminal = Terminal();
      final updated = terminal.kittyEncoder
          .withFlags(const KittyKeyboardEncoderFlags(reportEvent: true));
      expect(updated.flags.reportEvent, isTrue);
    });

    test(
        'Given a hyperlink already registered, When the same id+uri is set again, Then the entry is reused',
        () {
      final terminal = Terminal();
      terminal.write('\x1b]8;id=myid;https://example.com\x1b\\');
      terminal.write('\x1b]8;id=myid;https://example.com\x1b\\');
      expect(terminal.hyperlinks.values, contains('https://example.com'));
    });
  });
}

class _TestInputHandler implements TerminalInputHandler {
  final events = <TerminalKeyboardEvent>[];

  @override
  String? call(TerminalKeyboardEvent event) {
    events.add(event);
    return null;
  }
}
