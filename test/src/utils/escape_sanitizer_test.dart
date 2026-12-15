import 'dart:math';

import 'package:test/test.dart';
import 'package:kterm/src/utils/escape_sanitizer.dart';

void main() {
  group('stripEscapeSequences', () {
    group('plain text', () {
      test('Given ASCII text, When stripped, Then returns it unchanged', () {
        expect(stripEscapeSequences('hello world'), equals('hello world'));
      });

      test('Given CJK and emoji, When stripped, Then keeps surrogate pairs',
          () {
        expect(stripEscapeSequences('中文😀'), equals('中文😀'));
      });

      test('Given tabs and newlines, When stripped, Then keeps them', () {
        expect(stripEscapeSequences('a\tb\nc\rd'), equals('a\tb\nc\rd'));
      });

      test('Given text with % and \$ and #, When stripped, Then keeps them',
          () {
        expect(
            stripEscapeSequences(r'100% $HOME #8'), equals(r'100% $HOME #8'));
      });
    });

    group('CSI sequences', () {
      test('Given SGR colors, When stripped, Then keeps only visible text', () {
        expect(
          stripEscapeSequences('\x1b[31mred\x1b[0m'),
          equals('red'),
        );
      });

      test('Given private-mode CSI, When stripped, Then drops whole sequence',
          () {
        expect(stripEscapeSequences('a\x1b[?25lb'), equals('ab'));
      });

      test(
          'Given colon-parameter CSI, When stripped, Then drops whole sequence',
          () {
        expect(stripEscapeSequences('\x1b[4:5mx'), equals('x'));
      });

      test('Given CSI with intermediates, When stripped, Then drops it', () {
        expect(stripEscapeSequences('\x1b[1 qok'), equals('ok'));
      });

      test('Given CSI without final byte, When stripped, Then drops only it',
          () {
        expect(stripEscapeSequences('pre\x1b[12;34'), equals('pre'));
      });

      test(
          'Given truncated CSI followed by text, When stripped, Then text '
          'survives', () {
        expect(stripEscapeSequences('\x1b[31mred'), equals('red'));
      });
    });

    group('escape strings', () {
      test(
          'Given OSC 8 hyperlink with BEL, When stripped, Then whole link '
          'is dropped', () {
        const input = 'a\x1b]8;;https://example.com\x07link'
            '\x1b]8;;\x07b';
        expect(stripEscapeSequences(input), equals('alinkb'));
      });

      test(
          'Given OSC terminated by ST, When stripped, Then whole string '
          'is dropped', () {
        expect(stripEscapeSequences('a\x1b]0;title\x1b\\b'), equals('ab'));
      });

      test(
          'Given unterminated OSC, When stripped, Then stops before the next '
          'escape', () {
        expect(
          stripEscapeSequences('a\x1b]0;title\x1b[31mb'),
          equals('ab'),
        );
      });

      test(
          'Given unterminated OSC, When stripped, Then stops before a control '
          'character', () {
        expect(stripEscapeSequences('a\x1b]0;title\nb'), equals('a\nb'));
      });

      test(
          'Given DCS/SOS/PM/APC with ST, When stripped, Then payload is '
          'dropped', () {
        for (final intro in ['\x1bP', '\x1bX', '\x1b^', '\x1b_']) {
          expect(
            stripEscapeSequences('a${intro}payload\x1b\\b'),
            equals('ab'),
            reason: 'intro ${intro.codeUnits}',
          );
        }
      });

      test('Given APC, When stripped, Then payload does not leak', () {
        expect(stripEscapeSequences('\x1b_payload\x1b\\'), equals(''));
      });

      test(
          'Given string terminated by 8-bit ST, When stripped, Then payload '
          'is dropped', () {
        expect(
          stripEscapeSequences('a\x1b]0;t\u009cb'),
          equals('ab'),
        );
      });
    });

    group('char set designation and other ESC intermediates', () {
      test('Given SCS designation, When stripped, Then final byte is dropped',
          () {
        expect(stripEscapeSequences('\x1b(Bx'), equals('x'));
        expect(stripEscapeSequences('\x1b)0x'), equals('x'));
      });

      test(
          'Given ESC % G / # 8 / \$ B / ( B, When stripped, Then nothing '
          'leaks', () {
        for (final seq in ['\x1b%G', '\x1b#8', '\x1b\$B', '\x1b(0']) {
          expect(
            stripEscapeSequences('a${seq}utf8b'),
            equals('autf8b'),
            reason: 'seq ${seq.codeUnits}',
          );
        }
      });

      test(
          'Given ESC with multiple intermediates, When stripped, Then all '
          'are consumed', () {
        expect(stripEscapeSequences('\x1b  Bx'), equals('x'));
      });

      test(
          'Given dangling ESC intermediate, When stripped, Then it is '
          'dropped', () {
        expect(stripEscapeSequences('ab\x1b('), equals('ab'));
      });
    });

    group('Fe escapes and shifts', () {
      test('Given save/restore/RIS/etc, When stripped, Then dropped', () {
        for (final seq in [
          '\x1b7',
          '\x1b8',
          '\x1b=',
          '\x1b>',
          '\x1bc',
          '\x1bM',
          '\x1bD',
          '\x1bE',
          '\x1b\\'
        ]) {
          expect(
            stripEscapeSequences('a${seq}b'),
            equals('ab'),
            reason: 'seq ${seq.codeUnits}',
          );
        }
      });

      test('Given SS2/SS3 with final, When stripped, Then both dropped', () {
        expect(stripEscapeSequences('a\x1bOPb'), equals('ab'));
        // SS2 marks the following byte as the shifted graphic character, so
        // it is consumed along with the shift.
        expect(stripEscapeSequences('a\x1bNb'), equals('a'));
      });

      test('Given lone trailing ESC, When stripped, Then it is dropped', () {
        expect(stripEscapeSequences('abc\x1b'), equals('abc'));
      });
    });

    group('8-bit C1 controls', () {
      test('Given 8-bit CSI, When stripped, Then sequence is dropped', () {
        expect(stripEscapeSequences('a\u009b31mb'), equals('ab'));
      });

      test('Given 8-bit OSC/DCS/PM/APC, When stripped, Then string is dropped',
          () {
        for (final c in ['\u009d', '\u0090', '\u009e', '\u009f']) {
          expect(
            stripEscapeSequences('a${c}payload\u009cb'),
            equals('ab'),
            reason: 'C1 ${c.codeUnitAt(0)}',
          );
        }
      });

      test('Given other C1 control, When stripped, Then it is dropped', () {
        expect(stripEscapeSequences('a\u0085b'), equals('ab'));
      });
    });

    group('invariants', () {
      test('Given any input, When stripped, Then output has no ESC or C1', () {
        final rng = Random(2026);
        final pieces = [
          'abc',
          '中文',
          '😀',
          ' ',
          '\t',
          '\n',
          '\x1b[31m',
          '\x1b[?25l',
          '\x1b]0;t\x07',
          '\x1bPp\x1b\\',
          '\x1b(B',
          '\x1b%G',
          '\x1b_apc\x1b\\',
          '\x1b7',
          '\x1b',
          '\u009b2J',
          '\u009dosc\u009c',
          '\u0085',
        ];
        for (var n = 0; n < 200; n++) {
          final input = List.generate(
            rng.nextInt(12) + 1,
            (_) => pieces[rng.nextInt(pieces.length)],
          ).join();
          final stripped = stripEscapeSequences(input);
          expect(stripped.contains('\x1b'), isFalse, reason: 'input=$input');
          for (final unit in stripped.codeUnits) {
            expect(unit >= 0x80 && unit <= 0x9f, isFalse,
                reason: 'input=$input codeUnit=$unit');
          }
          // Idempotent: stripping the result changes nothing.
          expect(stripEscapeSequences(stripped), equals(stripped));
        }
      });

      test(
          'Given known text pieces separated by sequences, When stripped, '
          'Then text is preserved in order', () {
        final rng = Random(7);
        final words = ['a', 'bc', '中文', '😀', ' ', 'x\ty'];
        for (var n = 0; n < 200; n++) {
          final buffer = StringBuffer();
          final expected = StringBuffer();
          for (var k = 0; k < 8; k++) {
            final w = words[rng.nextInt(words.length)];
            buffer.write(w);
            expected.write(w);
            buffer.write('\x1b[3${rng.nextInt(8)}m');
          }
          final input = buffer.toString();
          expect(stripEscapeSequences(input), equals(expected.toString()));
        }
      });
    });
  });
}
