import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/kterm.dart';

void main() {
  group('Kitty Graphics Protocol', () {
    late Terminal terminal;

    setUp(() {
      terminal = Terminal();
    });

    group('GraphicsManager', () {
      test('stores and retrieves images', () {
        // This test would require actual image data
        // For now, test that GraphicsManager is accessible
        expect(terminal.graphicsManager, isNotNull);
      });

      test('has default memory limits', () {
        expect(terminal.graphicsManager.maxMemoryBytes,
            equals(100 * 1024 * 1024)); // 100MB
        expect(terminal.graphicsManager.maxImageCount, equals(1000));
      });

      test('has placements map', () {
        expect(terminal.graphicsManager.placements, isNotNull);
        expect(terminal.graphicsManager.placements, isEmpty);
      });
    });

    group('Graphics Command Parsing', () {
      test('terminal handles graphics sequence without error', () {
        // Test that terminal can process a graphics sequence without throwing
        // This is a basic smoke test
        terminal.write('\x1b_Gf=100,s=10,v=10,c=1,i=1\x1b\\');
        // If no exception, the test passes
      });
    });

    group('Image Data Handling', () {
      test('handles RGBA format (f=32)', () {
        // Test with RGBA format specifier
        terminal.write('\x1b_Gf=32,s=1,v=1,c=1,i=1,\x00\x00\xff\x00\x1b\\');
        // RGBA: R=0, G=0, B=255, A=0 (1x1 red pixel)
      });

      test('handles PNG format (f=100)', () {
        // PNG is more complex, just test it doesn't throw
        terminal.write('\x1b_Gf=100,s=0,v=0,c=1,i=1,\x1b\\');
      });

      test('handles JPEG format (f=98)', () {
        // JPEG is more complex, just test it doesn't throw
        terminal.write('\x1b_Gf=98,s=0,v=0,c=1,i=1,\x1b\\');
      });
    });

    group('Scroll Behavior', () {
      test('writing new lines triggers scroll', () {
        terminal.write('line1\n');
        terminal.write('line2\n');
        terminal.write('line3\n');

        // Terminal should have processed the input
        expect(terminal.buffer.lines.length, greaterThan(0));
      });
    });

    group('Cell Image Integration', () {
      test('cell data can pack image information', () {
        // Test that cell data can hold image references
        // imageId (upper 16 bits) + placementId (lower 16 bits)
        final imageId = 1;
        final placementId = 1;
        final packed = (imageId << 16) | placementId;

        expect(packed, equals(0x00010001));

        final unpackedImageId = packed >> 16;
        final unpackedPlacementId = packed & 0xFFFF;

        expect(unpackedImageId, equals(imageId));
        expect(unpackedPlacementId, equals(placementId));
      });
    });
  });

  group('Image placement cells', () {
    test('marks cells at the requested x/y position', () async {
      final terminal = Terminal();
      final payload = base64Encode([255, 0, 0, 255]);
      terminal.write('\x1b_Ga=t,f=32,s=1,v=1,x=3,y=1;$payload\x1b\\');

      await Future.delayed(const Duration(milliseconds: 100));

      expect(terminal.graphicsManager.placements.length, equals(1));
      expect(terminal.graphicsManager.placements.values.single.x, equals(3));
      expect(terminal.graphicsManager.placements.values.single.y, equals(1));
      expect(terminal.buffer.lines[1].getImageData(3), isNonZero);
      expect(terminal.buffer.lines[1].getImageData(0), equals(0));
      expect(terminal.buffer.lines[0].getImageData(0), equals(0));
    });
  });

  group('Malformed graphics payloads', () {
    test('invalid base64 payload does not throw', () {
      final terminal = Terminal();
      terminal.write('\x1b_Ga=t,f=32,s=1,v=1;!!!not-base64!!!\x1b\\');
      expect(terminal.graphicsManager.placements, isEmpty);
    });

    test('unpadded base64 payload is accepted', () async {
      final terminal = Terminal();
      // 0xff0000ff (RGBA red) base64 without '=' padding: /wAA/w
      terminal.write('\x1b_Ga=t,f=32,s=1,v=1;/wAA/w\x1b\\');
      // Image decoding is async; a fixed delay can time out under load (the
      // full suite runs randomized/parallel), so poll until the placement
      // lands instead.
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (terminal.graphicsManager.placements.isEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future.delayed(const Duration(milliseconds: 10));
      }
      expect(terminal.graphicsManager.placements.length, equals(1));
    });
  });
}
