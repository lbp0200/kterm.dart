import 'package:test/test.dart';
import 'package:kterm/src/utils/debugger.dart';

void main() {
  group('TerminalDebugger - Comprehensive Coverage', () {
    group('SBC - Single Byte Control characters', () {
      test('Given debugger, When writing bell (0x07), Then records bell', () {
        final debugger = TerminalDebugger();
        debugger.write('\x07');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('bell'))), isTrue);
      });

      test('Given debugger, When writing backspace (0x08), Then records backspaceReturn', () {
        final debugger = TerminalDebugger();
        debugger.write('\x08');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('backspace'))), isTrue);
      });

      test('Given debugger, When writing tab (0x09), Then records tab', () {
        final debugger = TerminalDebugger();
        debugger.write('\t');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('tab'))), isTrue);
      });

      test('Given debugger, When writing linefeed (0x0A), Then records lineFeed', () {
        final debugger = TerminalDebugger();
        debugger.write('\n');
        expect(debugger.commands.any((c) => c.explanation.any((e) => e.contains('lineFeed'))), isTrue);
      });

      test('Given debugger, When writing carriage return (0x0D), Then records carriageReturn', () {
        final debugger = TerminalDebugger();
        debugger.write('\r');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('carriageReturn'))),
            isTrue);
      });

      test('Given debugger, When writing shift out (0x0E), Then records shiftOut', () {
        final debugger = TerminalDebugger();
        debugger.write('\x0E');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('shiftOut'))), isTrue);
      });

      test('Given debugger, When writing shift in (0x0F), Then records shiftIn', () {
        final debugger = TerminalDebugger();
        debugger.write('\x0F');
        expect(
            debugger.commands.any((c) => c.explanation.any((e) => e.contains('shiftIn'))), isTrue);
      });

      test('Given debugger, When writing unknown SBC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x01');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('ANSI ESC sequences', () {
      test('Given debugger, When writing ESC 7, Then records saveCursor', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b7');
        expect(debugger.commands.any((c) => c.explanation.any((e) => e.contains('saveCursor'))),
            isTrue);
      });

      test('Given debugger, When writing ESC 8, Then records restoreCursor', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b8');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('restoreCursor'))),
            isTrue);
      });

      test('Given debugger, When writing ESC D, Then records index', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bD');
        expect(debugger.commands.any((c) => c.explanation.any((e) => e.contains('index'))), isTrue);
      });

      test('Given debugger, When writing ESC E, Then records nextLine', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bE');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('nextLine'))), isTrue);
      });

      test('Given debugger, When writing ESC H, Then records setTabStop', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bH');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setTapStop'))), isTrue);
      });

      test('Given debugger, When writing ESC M, Then records reverseIndex', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bM');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('reverseIndex'))), isTrue);
      });

      test('Given debugger, When writing ESC c, Then records fullReset', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bc');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('fullReset'))), isTrue);
      });

      test('Given debugger, When writing ESC (, Then records designateCharset', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b(B');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('designateCharset'))), isTrue);
      });

      test('Given debugger, When writing unknown ESC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bX');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('CSI - Control Sequence Introducer', () {
      test('Given debugger, When writing CSI cursor position (CUP), Then records setCursor', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[10;20H');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursor'))), isTrue);
      });

      test('Given debugger, When writing CSI CHA, Then records setCursorX', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[15G');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorX'))), isTrue);
      });

      test('Given debugger, When writing CSI VPA, Then records setCursorY', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5d');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorY'))), isTrue);
      });

      test('Given debugger, When writing CSI DA1, Then records sendPrimaryDeviceAttributes', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[c');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('sendPrimaryDeviceAttributes'))),
            isTrue);
      });

      test('Given debugger, When writing CSI TBC 0, Then records clearTabStopUnderCursor', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[0g');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('clearTabStopUnderCursor'))),
            isTrue);
      });

      test('Given debugger, When writing CSI TBC 3, Then records clearAllTabStops', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3g');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('clearAllTabStops'))), isTrue);
      });

      test('Given debugger, When writing CSI CUB, Then records moveCursorX', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5D');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('moveCursorX'))), isTrue);
      });

      test('Given debugger, When writing CSI CUF, Then records moveCursorX', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5C');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('moveCursorX'))), isTrue);
      });

      test('Given debugger, When writing CSI CUU, Then records moveCursorY', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3A');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('moveCursorY'))), isTrue);
      });

      test('Given debugger, When writing CSI CUD, Then records moveCursorY', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3B');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('moveCursorY'))), isTrue);
      });

      test('Given debugger, When writing CSI DA2, Then records sendSecondaryDeviceAttributes', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[>c');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('sendSecondaryDeviceAttributes'))),
            isTrue);
      });

      test('Given debugger, When writing CSI DA3, Then records sendTertiaryDeviceAttributes', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[=c');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('sendTertiaryDeviceAttributes'))),
            isTrue);
      });

      test('Given debugger, When writing CSI DSR 5, Then records sendOperatingStatus', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5n');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('sendOperatingStatus'))), isTrue);
      });

      test('Given debugger, When writing CSI CPR 6, Then records sendCursorPosition', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[6n');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('sendCursorPosition'))), isTrue);
      });

      test('Given debugger, When writing CSI DECSTBM, Then records setMargins', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[1;10r');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setMargins'))), isTrue);
      });

      test('Given debugger, When writing CSI CNL, Then records cursorNextLine', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2E');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('cursorNextLine'))), isTrue);
      });

      test('Given debugger, When writing CSI CPL, Then records cursorPrecedingLine', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2F');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('cursorPrecedingLine'))), isTrue);
      });

      test('Given debugger, When writing CSI ED 0, Then records eraseDisplayBelow', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[0J');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseDisplayBelow'))), isTrue);
      });

      test('Given debugger, When writing CSI ED 1, Then records eraseDisplayAbove', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[1J');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseDisplayAbove'))), isTrue);
      });

      test('Given debugger, When writing CSI ED 2, Then records eraseDisplay', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2J');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseDisplay'))), isTrue);
      });

      test('Given debugger, When writing CSI ED 3, Then records eraseScrollbackOnly', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3J');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseScrollbackOnly'))),
            isTrue);
      });

      test('Given debugger, When writing CSI EL 0, Then records eraseLineRight', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[0K');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseLineRight'))), isTrue);
      });

      test('Given debugger, When writing CSI EL 1, Then records eraseLineLeft', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[1K');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseLineLeft'))), isTrue);
      });

      test('Given debugger, When writing CSI EL 2, Then records eraseLine', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2K');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseLine'))), isTrue);
      });

      test('Given debugger, When writing CSI IL, Then records insertLines', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2L');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('insertLines'))), isTrue);
      });

      test('Given debugger, When writing CSI DL, Then records deleteLines', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2M');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('deleteLines'))), isTrue);
      });

      test('Given debugger, When writing CSI DCH, Then records deleteChars', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3P');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('deleteChars'))), isTrue);
      });

      test('Given debugger, When writing CSI SU, Then records scrollUp', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2S');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('scrollUp'))), isTrue);
      });

      test('Given debugger, When writing CSI SD, Then records scrollDown', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2T');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('scrollDown'))), isTrue);
      });

      test('Given debugger, When writing CSI ECH, Then records eraseChars', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3X');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseChars'))), isTrue);
      });

      test('Given debugger, When writing CSI ICH, Then records insertBlankChars', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3@');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('insertBlankChars'))), isTrue);
      });

      test('Given debugger, When writing CSI ECH with large param, Then records eraseChars', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[99X'); // ECH - Erase Characters
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('eraseChars'))), isTrue);
      });

      test('Given debugger, When writing CSI REP, Then records repeatPreviousCharacter', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5b');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('repeatPreviousCharacter'))),
            isTrue);
      });

      test('Given debugger, When writing CSI resize, Then records resize', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[8;24;80t');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('resize'))), isTrue);
      });

      test('Given debugger, When writing CSI window manipulation (14t), Then no command recognized', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[14t'); // Window manipulation - not implemented in parser
        expect(debugger.commands, isEmpty);
      });
    });

    group('DEC Private Modes', () {
      test('Given debugger, When writing DECSET 1, Then records setCursorKeysMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorKeysMode'))), isTrue);
      });

      test('Given debugger, When writing DECRST 1, Then records setCursorKeysMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1l');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorKeysMode'))), isTrue);
      });

      test('Given debugger, When writing DECANM, Then records setAnsiMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?2h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setAnsiMode'))), isTrue);
      });

      test('Given debugger, When writing DECSCNM, Then records setReverseDisplayMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?5h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setReverseDisplayMode'))),
            isTrue);
      });

      test('Given debugger, When writing DECOM, Then records setOriginMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?6h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setOriginMode'))), isTrue);
      });

      test('Given debugger, When writing DECCOLM, Then records setColumnMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?3h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setColumnMode'))), isTrue);
      });

      test('Given debugger, When writing DECAWM, Then records setAutoWrapMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?7h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setAutoWrapMode'))), isTrue);
      });

      test('Given debugger, When writing DECSET 9, Then records setMouseMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?9h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setMouseMode'))), isTrue);
      });

      test('Given debugger, When writing DECSET 12, Then records setCursorBlinkMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?12h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorBlinkMode'))),
            isTrue);
      });

      test('Given debugger, When writing DECTCEM 25, Then records setCursorVisibleMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?25h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorVisibleMode'))),
            isTrue);
      });

      test('Given debugger, When writing alternate screen, Then records useAltBuffer', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1049h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('useAltBuffer'))), isTrue);
      });

      test('Given debugger, When writing main screen, Then records useMainBuffer', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1049l');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('useMainBuffer'))), isTrue);
      });

      test('Given debugger, When writing DECPAM/DECPNM, Then records setAppKeypadMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b=');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setAppKeypadMode'))), isTrue);
        debugger.write('\x1b>');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setAppKeypadMode'))), isTrue);
      });

      test('Given debugger, When writing focus reporting, Then records setReportFocusMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1004h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setReportFocusMode'))), isTrue);
      });

      test('Given debugger, When writing mouse report mode, Then records setMouseReportMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1006h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setMouseReportMode'))), isTrue);
      });

      test('Given debugger, When writing alt buffer mouse scroll, Then records setAltBufferMouseScrollMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?1007h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setAltBufferMouseScrollMode'))),
            isTrue);
      });

      test('Given debugger, When writing bracketed paste, Then records setBracketedPasteMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?2004h');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setBracketedPasteMode'))),
            isTrue);
      });

      test('Given debugger, When writing unknown DEC mode, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?9999h');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('SGR - Select Graphic Rendition', () {
      test('Given debugger, When writing SGR 0, Then records resetCursorStyle', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[0m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('resetCursorStyle'))), isTrue);
      });

      test('Given debugger, When writing SGR 1, Then records setCursorBold', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[1m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorBold'))), isTrue);
      });

      test('Given debugger, When writing SGR 2, Then records setCursorFaint', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[2m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorFaint'))), isTrue);
      });

      test('Given debugger, When writing SGR 3, Then records setCursorItalic', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[3m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorItalic'))), isTrue);
      });

      test('Given debugger, When writing SGR 4, Then records setCursorUnderline', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[4m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorUnderline'))), isTrue);
      });

      test('Given debugger, When writing SGR 5, Then records setCursorBlink', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[5m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorBlink'))), isTrue);
      });

      test('Given debugger, When writing SGR 7, Then records setCursorInverse', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[7m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorInverse'))), isTrue);
      });

      test('Given debugger, When writing SGR 8, Then records setCursorInvisible', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[8m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorInvisible'))), isTrue);
      });

      test('Given debugger, When writing SGR 9, Then records setCursorStrikethrough', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[9m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorStrikethrough'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 22, Then records unsetCursorFaint (turns off bold and faint)', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[22m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorFaint'))), isTrue);
      });

      test('Given debugger, When writing SGR 23, Then records unsetCursorItalic', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[23m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorItalic'))), isTrue);
      });

      test('Given debugger, When writing SGR 24, Then records unsetCursorUnderline', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[24m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorUnderline'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 25, Then records unsetCursorBlink', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[25m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorBlink'))), isTrue);
      });

      test('Given debugger, When writing SGR 27, Then records unsetCursorInverse', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[27m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorInverse'))), isTrue);
      });

      test('Given debugger, When writing SGR 28, Then records unsetCursorInvisible', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[28m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorInvisible'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 29, Then records unsetCursorStrikethrough', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[29m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unsetCursorStrikethrough'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 4:style, Then records setCursorUnderlineStyle', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[4:3m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setCursorUnderlineStyle'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 58:5, Then records setUnderlineColor256', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[58:5:10m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setUnderlineColor256'))), isTrue);
      });

      test('Given debugger, When writing SGR 58:2, Then records setUnderlineColorRgb', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[58:2:255:0:0m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setUnderlineColorRgb'))), isTrue);
      });

      test('Given debugger, When writing SGR 59, Then records resetUnderlineColor', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[59m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('resetUnderlineColor'))), isTrue);
      });

      test('Given debugger, When writing SGR 30-37, Then records setForegroundColor16', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[31m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setForegroundColor16'))),
            isTrue);
      });

      test('Given debugger, When writing SGR 38:5, Then records setForegroundColor256', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[38:5:10m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setForegroundColor256'))), isTrue);
      });

      test('Given debugger, When writing SGR 38:2, Then records setForegroundColorRgb', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[38:2:255:0:0m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setForegroundColorRgb'))), isTrue);
      });

      test('Given debugger, When writing SGR 39, Then records resetForeground', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[39m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('resetForeground'))), isTrue);
      });

      test('Given debugger, When writing SGR 40-47, Then records setBackgroundColor16', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[41m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setBackgroundColor16'))), isTrue);
      });

      test('Given debugger, When writing SGR 48:5, Then records setBackgroundColor256', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[48:5:10m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setBackgroundColor256'))), isTrue);
      });

      test('Given debugger, When writing SGR 48:2, Then records setBackgroundColorRgb', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[48:2:0:255:0m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setBackgroundColorRgb'))), isTrue);
      });

      test('Given debugger, When writing SGR 49, Then records resetBackground', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[49m');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('resetBackground'))), isTrue);
      });

      test('Given debugger, When writing unsupported SGR, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[999m');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('Kitty Keyboard Protocol', () {
      test('Given debugger, When writing CSI > 1 u, Then records setKittyMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[>1u');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setKittyMode'))), isTrue);
      });

      test('Given debugger, When writing CSI > 0 u, Then records setKittyMode', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[>0u');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setKittyMode'))), isTrue);
      });

      test('Given debugger, When writing CSI > + n u, Then records pushKittyFlags', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[>+1u');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('pushKittyFlags'))), isTrue);
      });

      test('Given debugger, When writing CSI > - u, Then records popKittyFlags', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[>-u');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('popKittyFlags'))), isTrue);
      });
    });

    group('OSC - Operating System Command', () {
      test('Given debugger, When writing OSC 0, Then records setTitle', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]0;Test Title\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setTitle'))), isTrue);
      });

      test('Given debugger, When writing OSC 1, Then records setIconName', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]1;Test Icon\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setIconName'))), isTrue);
      });

      test('Given debugger, When writing OSC 2, Then records setTitle', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]2;Test Title\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setTitle'))), isTrue);
      });

      test('Given debugger, When writing OSC 8, Then records setHyperlink', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]8;;https://example.com\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('setHyperlink'))), isTrue);
      });

      test('Given debugger, When writing OSC 52, Then records handleClipboard', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]52;c;dGVzdA==\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('handleClipboard'))), isTrue);
      });

      test('Given debugger, When writing OSC 99/777, Then records handleNotification', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]99;title;body\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('handleNotification'))), isTrue);
      });

      test('Given debugger, When writing OSC 133, Then records handleShellIntegration', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]133;A\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('handleShellIntegration'))), isTrue);
      });

      test('Given debugger, When writing OSC 30001/30101, Then records unknownOSC (not implemented)', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]30001\x07');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('unknownOSC')) && c.error == true), isTrue);
      });

      test('Given debugger, When writing DCS, Then records handleDcs', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bP+qtest\x1b\\');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('handleDcs'))), isTrue);
      });

      test('Given debugger, When writing unknown OSC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]9999\x07');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('Kitty Graphics Protocol', () {
      test('Given debugger, When writing graphics command, Then records graphicsCommandStart', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b_Ga=1,m=1\x1b\\');
        expect(debugger.commands
                .any((c) => c.explanation.any((e) => e.contains('graphicsCommandStart'))), isTrue);
      });
    });

    group('Error handling', () {
      test('Given debugger, When writing unknown SBC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x01');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unknown ESC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1bX');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unknown CSI, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[99Y'); // Unknown CSI final byte Y
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unsupported SGR, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[999m');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unknown DEC mode, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[?9999h');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unknown mode, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[99h');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });

      test('Given debugger, When writing unknown OSC, Then records error', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b]9999\x07');
        expect(debugger.commands.any((c) => c.error == true), isTrue);
      });
    });

    group('Combined sequences', () {
      test('Given debugger, When writing complex CSI sequence, Then parses multiple params', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[38:2:255:0:0;48:2:0:255:0m');
        expect(debugger.commands.isNotEmpty, isTrue);
      });

      test('Given debugger, When writing multiple ESC sequences, Then records all', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[1m\x1b[31m\x1b[4m');
        expect(debugger.commands.length, greaterThanOrEqualTo(3));
      });

      test('Given debugger, When writing mixed text and escapes, Then handles correctly', () {
        final debugger = TerminalDebugger();
        debugger.write('Hello \x1b[31mWorld\x1b[0m!');
        expect(debugger.recorded.length, greaterThan(15));
        expect(debugger.commands.isNotEmpty, isTrue);
      });
    });

    group('_escape helper', () {
      test('Given _escape, When ESC char, Then returns ESC', () {
        final debugger = TerminalDebugger();
        debugger.write('\x1b[31m');
        final cmd = debugger.commands.firstWhere(
            (c) => c.explanation.any((e) => e.contains('setForeground')));
        expect(cmd.escapedChars, contains('ESC'));
      });

      test('Given _escape, When control char < 32, Then returns ^0xhex', () {
        final debugger = TerminalDebugger();
        debugger.write('\x07');
        final cmd = debugger.commands
            .firstWhere((c) => c.explanation.any((e) => e.contains('bell')));
        expect(cmd.escapedChars, isNotEmpty);
      });

      test('Given _escape, When DEL (127), Then handles', () {
        final debugger = TerminalDebugger();
        debugger.write('\x7f');
        expect(debugger.recorded, isNotEmpty);
      });

      test('Given _escape, When printable char, Then returns char', () {
        final debugger = TerminalDebugger();
        debugger.write('A');
        expect(debugger.recorded, [65]);
      });
    });

    group('Observable behavior', () {
      test('Given debugger, When listener added, Then notified on write', () {
        final debugger = TerminalDebugger();
        int count = 0;
        debugger.addListener(() => count++);
        debugger.write('test');
        expect(count, 1);
      });

      test('Given debugger, When listener removed, Then not notified', () {
        final debugger = TerminalDebugger();
        bool called = false;
        void listener() => called = true;
        debugger.addListener(listener);
        debugger.write('a');
        expect(called, isTrue);
        called = false;
        debugger.removeListener(listener);
        debugger.write('b');
        expect(called, isFalse);
      });

      test('Given debugger, When multiple listeners, Then all notified', () {
        final debugger = TerminalDebugger();
        int count = 0;
        for (int i = 0; i < 5; i++) {
          debugger.addListener(() => count++);
        }
        debugger.write('test');
        expect(count, 5);
      });
    });
  });
}