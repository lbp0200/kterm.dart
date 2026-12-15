import 'package:test/test.dart';
import 'package:kterm/src/core/input/keytab/keytab.dart';
import 'package:kterm/kterm.dart';

void main() {
  group('defaultInputHandler', () {
    test('supports numpad enter', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);
      terminal.keyInput(TerminalKey.numpadEnter);
      expect(output, ['\r']);
    });
  });

  group('KeytabInputHandler', () {
    test('can insert modifier code', () {
      final handler = KeytabInputHandler(
        Keytab.parse(r'key Home +AnyMod : "\E[1;*H"'),
      );

      final terminal = Terminal(inputHandler: handler);

      late String output;

      terminal.onOutput = (data) {
        output = data;
      };

      terminal.keyInput(TerminalKey.home, ctrl: true);

      expect(output, '\x1b[1;5H');

      terminal.keyInput(TerminalKey.home, shift: true);

      expect(output, '\x1b[1;2H');
    });

    test('emits VT52 sequences when DECANM is reset (CSI ? 2 l)', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);

      // Default state is ANSI mode: Up sends the ANSI CSI sequence.
      expect(terminal.ansiMode, isTrue);
      terminal.keyInput(TerminalKey.arrowUp);
      expect(output.last, '\x1b[A');

      // DECANM reset switches the terminal to VT52 mode: Up sends ESC A.
      terminal.write('\x1b[?2l');
      expect(terminal.ansiMode, isFalse);
      terminal.keyInput(TerminalKey.arrowUp);
      expect(output.last, '\x1bA');

      // DECANM set restores ANSI mode.
      terminal.write('\x1b[?2h');
      expect(terminal.ansiMode, isTrue);
      terminal.keyInput(TerminalKey.arrowUp);
      expect(output.last, '\x1b[A');
    });

    test('Shift+Tab emits plain tab in VT52 mode, backtab in ANSI mode', () {
      final output = <String>[];
      final terminal = Terminal(onOutput: output.add);

      terminal.write('\x1b[?2l'); // VT52 mode
      terminal.keyInput(TerminalKey.tab, shift: true);
      expect(output.last, '\t');

      terminal.write('\x1b[?2h'); // ANSI mode
      terminal.keyInput(TerminalKey.tab, shift: true);
      expect(output.last, '\x1b[Z');
    });
  });

  group('CascadeInputHandler', () {
    TerminalKeyboardEvent eventFor(TerminalKey key) {
      final terminal = Terminal();
      return TerminalKeyboardEvent(
        key: key,
        shift: false,
        ctrl: false,
        alt: false,
        state: terminal,
        altBuffer: false,
        platform: TerminalTargetPlatform.macos,
      );
    }

    test('returns first non-null result in order', () {
      const handler = CascadeInputHandler([
        _FixedHandler(null),
        _FixedHandler('second'),
        _FixedHandler('third'),
      ]);
      expect(handler(eventFor(TerminalKey.keyA)), 'second');
    });

    test('returns null when all handlers decline', () {
      const handler = CascadeInputHandler([
        _FixedHandler(null),
        _FixedHandler(null),
      ]);
      expect(handler(eventFor(TerminalKey.keyA)), isNull);
    });

    test('empty chain returns null', () {
      const handler = CascadeInputHandler([]);
      expect(handler(eventFor(TerminalKey.keyA)), isNull);
    });
  });

  group('CtrlInputHandler', () {
    const handler = CtrlInputHandler();

    TerminalKeyboardEvent eventFor(
      TerminalKey key, {
      bool ctrl = true,
      bool shift = false,
      bool alt = false,
    }) {
      final terminal = Terminal();
      return TerminalKeyboardEvent(
        key: key,
        shift: shift,
        ctrl: ctrl,
        alt: alt,
        state: terminal,
        altBuffer: false,
        platform: TerminalTargetPlatform.macos,
      );
    }

    test('ctrl+a produces 0x01, ctrl+z produces 0x1a', () {
      expect(handler(eventFor(TerminalKey.keyA)), '\x01');
      expect(handler(eventFor(TerminalKey.keyZ)), '\x1a');
    });

    test('declines without ctrl', () {
      expect(handler(eventFor(TerminalKey.keyA, ctrl: false)), isNull);
    });

    test('declines when shift or alt also pressed', () {
      expect(handler(eventFor(TerminalKey.keyA, shift: true)), isNull);
      expect(handler(eventFor(TerminalKey.keyA, alt: true)), isNull);
    });

    test('declines non-alphabetic keys', () {
      expect(handler(eventFor(TerminalKey.enter)), isNull);
      expect(handler(eventFor(TerminalKey.f1)), isNull);
    });
  });

  group('AltInputHandler', () {
    const handler = AltInputHandler();

    TerminalKeyboardEvent eventFor(
      TerminalKey key, {
      TerminalTargetPlatform platform = TerminalTargetPlatform.linux,
    }) {
      final terminal = Terminal();
      return TerminalKeyboardEvent(
        key: key,
        shift: false,
        ctrl: false,
        alt: true,
        state: terminal,
        altBuffer: false,
        platform: platform,
      );
    }

    test('alt+a produces ESC A on non-macOS', () {
      expect(handler(eventFor(TerminalKey.keyA)), '\x1bA');
    });

    test('returns null on macOS (IME composition)', () {
      expect(
        handler(
            eventFor(TerminalKey.keyA, platform: TerminalTargetPlatform.macos)),
        isNull,
      );
    });

    test('declines non-alphabetic keys', () {
      expect(handler(eventFor(TerminalKey.enter)), isNull);
    });
  });

  group('KeytabInputHandler.insertModifiers', () {
    const handler = KeytabInputHandler();

    TerminalKeyboardEvent eventFor({
      bool shift = false,
      bool ctrl = false,
      bool alt = false,
    }) {
      final terminal = Terminal();
      return TerminalKeyboardEvent(
        key: TerminalKey.home,
        shift: shift,
        ctrl: ctrl,
        alt: alt,
        state: terminal,
        altBuffer: false,
        platform: TerminalTargetPlatform.macos,
      );
    }

    test('maps modifier combos to SGR param codes', () {
      expect(handler.insertModifiers(eventFor(), '\x1b[1;*H'), '\x1b[1;*H');
      expect(
        handler.insertModifiers(eventFor(shift: true), '\x1b[1;*H'),
        '\x1b[1;2H',
      );
      expect(
        handler.insertModifiers(eventFor(alt: true), '\x1b[1;*H'),
        '\x1b[1;3H',
      );
      expect(
        handler.insertModifiers(eventFor(shift: true, alt: true), '\x1b[1;*H'),
        '\x1b[1;4H',
      );
      expect(
        handler.insertModifiers(eventFor(ctrl: true), '\x1b[1;*H'),
        '\x1b[1;5H',
      );
      expect(
        handler.insertModifiers(eventFor(shift: true, ctrl: true), '\x1b[1;*H'),
        '\x1b[1;6H',
      );
      expect(
        handler.insertModifiers(eventFor(ctrl: true, alt: true), '\x1b[1;*H'),
        '\x1b[1;7H',
      );
      expect(
        handler.insertModifiers(
            eventFor(shift: true, ctrl: true, alt: true), '\x1b[1;*H'),
        '\x1b[1;8H',
      );
    });
  });
  group('TerminalKeyboardEvent', () {
    TerminalKeyboardEvent event() {
      final terminal = Terminal();
      return TerminalKeyboardEvent(
        key: TerminalKey.home,
        shift: false,
        ctrl: false,
        alt: false,
        state: terminal,
        altBuffer: false,
        platform: TerminalTargetPlatform.macos,
      );
    }

    test('copyWith replaces only the given fields', () {
      final original = event();
      final copy = original.copyWith(
        key: TerminalKey.end,
        shift: true,
        ctrl: true,
        alt: true,
        altBuffer: true,
        platform: TerminalTargetPlatform.linux,
      );

      expect(copy.key, equals(TerminalKey.end));
      expect(copy.shift, isTrue);
      expect(copy.ctrl, isTrue);
      expect(copy.alt, isTrue);
      expect(copy.altBuffer, isTrue);
      expect(copy.platform, equals(TerminalTargetPlatform.linux));
      expect(copy.state, same(original.state));
      expect(original.key, equals(TerminalKey.home));
      expect(original.shift, isFalse);
    });

    test('toString includes every field', () {
      final text = event().toString();
      expect(text, contains('key: TerminalKey.home'));
      expect(text, contains('shift: false'));
      expect(text, contains('ctrl: false'));
      expect(text, contains('alt: false'));
      expect(text, contains('altBuffer: false'));
      expect(text, contains('platform: TerminalTargetPlatform.macos'));
    });
  });
}

class _FixedHandler implements TerminalInputHandler {
  const _FixedHandler(this.result);
  final String? result;

  @override
  String? call(TerminalKeyboardEvent event) => result;
}
