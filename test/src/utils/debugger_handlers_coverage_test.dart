import 'package:test/test.dart';
import 'package:kterm/src/utils/debugger.dart';

void main() {
  group('TerminalDebugger - uncovered handlers', () {
    test(
        'Given debugger, When writing soft reset (ESC [ ! p), Then records softReset',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[!p');
      expect(
          debugger.commands
              .any((c) => c.explanation.any((e) => e.contains('softReset'))),
          isTrue);
    });

    test(
        'Given debugger, When writing CSI 18 t (report window size), Then records sendSize',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[18t');
      expect(
          debugger.commands
              .any((c) => c.explanation.any((e) => e.contains('sendSize'))),
          isTrue);
    });

    test(
        'Given debugger, When writing insert mode on (ESC [ 4 h), Then records setInsertMode(true)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[4h');
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('setInsertMode(true)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing insert mode off (ESC [ 4 l), Then records setInsertMode(false)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[4l');
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('setInsertMode(false)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing line-feed mode on (ESC [ 20 h), Then records setLineFeedMode(true)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[20h');
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('setLineFeedMode(true)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing line-feed mode off (ESC [ 20 l), Then records setLineFeedMode(false)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[20l');
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('setLineFeedMode(false)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing SGR 21 (unset cursor bold), Then records unsetCursorBold',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b[21m');
      expect(
          debugger.commands.any(
              (c) => c.explanation.any((e) => e.contains('unsetCursorBold'))),
          isTrue);
    });

    test(
        'Given debugger, When writing OSC 10 ; ? (text size query), Then records handleTextSizeQuery(10)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b]10;?\x07');
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('handleTextSizeQuery(10)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing OSC 30001 (color stack push), Then records handleColorStack(push: true)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b]30001;push\x1b\\');
      expect(
          debugger.commands.any((c) => c.explanation
              .any((e) => e.contains('handleColorStack(push: true)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing OSC 30101 (color stack pop), Then records handleColorStack(push: false)',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b]30101;pop\x1b\\');
      expect(
          debugger.commands.any((c) => c.explanation
              .any((e) => e.contains('handleColorStack(push: false)'))),
          isTrue);
    });

    test(
        'Given debugger, When writing Kitty graphics chunk with more chunks (m=1), Then records graphicsDataChunk but not graphicsCommandEnd',
        () {
      final debugger = TerminalDebugger();
      // Payload 'aGVsbG8=' base64-decodes to 'hello' (5 bytes)
      debugger.write('\x1b_Gm=1;aGVsbG8=\x1b\\');
      expect(
          debugger.commands.any((c) => c.explanation
              .any((e) => e.contains('graphicsDataChunk(5 bytes)'))),
          isTrue);
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('graphicsCommandEnd'))),
          isFalse);
    });

    test(
        'Given debugger, When writing Kitty graphics final chunk (no more flag), Then records graphicsDataChunk and graphicsCommandEnd',
        () {
      final debugger = TerminalDebugger();
      debugger.write('\x1b_Ga=1;aGVsbG8=\x1b\\');
      expect(
          debugger.commands.any((c) => c.explanation
              .any((e) => e.contains('graphicsDataChunk(5 bytes)'))),
          isTrue);
      expect(
          debugger.commands.any((c) =>
              c.explanation.any((e) => e.contains('graphicsCommandEnd'))),
          isTrue);
    });
  });
}
