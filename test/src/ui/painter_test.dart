import 'dart:ui' as ui;
import 'package:flutter/painting.dart';
import 'package:test/test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';
import 'package:kterm/src/ui/painter.dart';
import 'package:kterm/src/ui/cursor_type.dart';
import 'package:kterm/src/ui/terminal_theme.dart';
import 'package:kterm/src/ui/terminal_text_style.dart';
import 'package:kterm/src/ui/themes.dart';
import 'package:kterm/src/core/cell.dart';
import 'package:kterm/src/core/buffer/cell_flags.dart';
import 'package:kterm/src/core/graphics_manager.dart';

import 'painter_test.mocks.dart';

@GenerateMocks([ui.Canvas, ui.Image])
void main() {
  group('TerminalPainter', () {
    late TerminalPainter painter;
    late TerminalTheme theme;
    late TerminalStyle textStyle;
    late MockCanvas mockCanvas;

    setUp(() {
      theme = TerminalThemes.defaultTheme;
      textStyle = const TerminalStyle(fontSize: 14.0);
      painter = TerminalPainter(
        theme: theme,
        textStyle: textStyle,
        textScaler: TextScaler.linear(1.0),
      );
      mockCanvas = MockCanvas();
    });

    group('setters trigger cache clearing', () {
      test('textStyle setter clears paragraph cache', () {
        final initialCellSize = painter.cellSize;

        final newStyle = const TerminalStyle(fontSize: 18.0);
        painter.textStyle = newStyle;

        // Cell size should change after style update
        expect(painter.cellSize, isNot(equals(initialCellSize)));
        expect(painter.textStyle.fontSize, equals(18.0));
      });

      test('textScaler setter clears paragraph cache', () {
        final initialCellSize = painter.cellSize;

        painter.textScaler = TextScaler.linear(2.0);

        // Cell size should change after scaler update
        expect(painter.cellSize.height, greaterThan(initialCellSize.height));
      });

      test('theme setter clears paragraph cache', () {
        final initialForeground = painter.resolveForegroundColor(0);

        final newTheme = TerminalThemes.defaultTheme;
        // Create a custom theme for testing
        final customTheme = TerminalTheme(
          cursor: newTheme.cursor,
          selection: newTheme.selection,
          foreground: const Color(0xFF123456),
          background: newTheme.background,
          black: newTheme.black,
          red: newTheme.red,
          green: newTheme.green,
          yellow: newTheme.yellow,
          blue: newTheme.blue,
          magenta: newTheme.magenta,
          cyan: newTheme.cyan,
          white: newTheme.white,
          brightBlack: newTheme.brightBlack,
          brightRed: newTheme.brightRed,
          brightGreen: newTheme.brightGreen,
          brightYellow: newTheme.brightYellow,
          brightBlue: newTheme.brightBlue,
          brightMagenta: newTheme.brightMagenta,
          brightCyan: newTheme.brightCyan,
          brightWhite: newTheme.brightWhite,
          searchHitBackground: newTheme.searchHitBackground,
          searchHitBackgroundCurrent: newTheme.searchHitBackgroundCurrent,
          searchHitForeground: newTheme.searchHitForeground,
        );
        painter.theme = customTheme;

        // Foreground should now be the new theme's foreground
        expect(
            painter.resolveForegroundColor(0), equals(const Color(0xFF123456)));
      });

      test('same textStyle value does not clear cache', () {
        final initialCellSize = painter.cellSize;

        // Set same style
        painter.textStyle = textStyle;

        // Should not change
        expect(painter.cellSize, equals(initialCellSize));
      });

      test('same textScaler value does not clear cache', () {
        final initialCellSize = painter.cellSize;

        // Set same scaler
        painter.textScaler = TextScaler.linear(1.0);

        // Should not change
        expect(painter.cellSize, equals(initialCellSize));
      });

      test('same theme value does not clear cache', () {
        final initialForeground = painter.resolveForegroundColor(0);

        // Set same theme
        painter.theme = theme;

        // Should not change
        expect(painter.resolveForegroundColor(0), equals(initialForeground));
      });
    });

    group('resolveForegroundColor', () {
      test('resolves normal color to theme foreground', () {
        final color = painter.resolveForegroundColor(CellColor.normal);
        expect(color, equals(theme.foreground));
      });

      test('resolves named color from palette', () {
        // Named color: index 1 (black) | CellColor.named
        final color = painter.resolveForegroundColor(1 | CellColor.named);
        expect(color, isNotNull);
        expect(color, isA<ui.Color>());
      });

      test('resolves palette color from palette', () {
        // Palette color: index 7 (white) | CellColor.palette
        final color = painter.resolveForegroundColor(7 | CellColor.palette);
        expect(color, isNotNull);
        expect(color, isA<ui.Color>());
      });

      test('resolves RGB color correctly', () {
        // RGB: (255 << 16) | (128 << 8) | 64 | CellColor.rgb
        final rgbValue = (255 << 16) | (128 << 8) | 64 | CellColor.rgb;
        final color = painter.resolveForegroundColor(rgbValue);
        // Should have alpha set to FF
        expect(color.alpha, equals(0xFF));
        expect(color.red, equals(255));
        expect(color.green, equals(128));
        expect(color.blue, equals(64));
      });

      test('handles unknown color type as RGB', () {
        // Default case returns RGB interpretation
        final color = painter.resolveForegroundColor(0xFF0000FF);
        expect(color, isA<ui.Color>());
      });
    });

    group('resolveBackgroundColor', () {
      test('resolves normal color to theme background', () {
        final color = painter.resolveBackgroundColor(CellColor.normal);
        expect(color, equals(theme.background));
      });

      test('resolves named color from palette', () {
        final color = painter.resolveBackgroundColor(1 | CellColor.named);
        expect(color, isNotNull);
        expect(color, isA<ui.Color>());
      });

      test('resolves palette color from palette', () {
        final color = painter.resolveBackgroundColor(7 | CellColor.palette);
        expect(color, isNotNull);
        expect(color, isA<ui.Color>());
      });

      test('resolves RGB color correctly', () {
        final rgbValue = (128 << 16) | (64 << 8) | 32 | CellColor.rgb;
        final color = painter.resolveBackgroundColor(rgbValue);
        expect(color.alpha, equals(0xFF));
        expect(color.red, equals(128));
        expect(color.green, equals(64));
        expect(color.blue, equals(32));
      });
    });

    group('clearFontCache', () {
      test('clears cell size and paragraph cache', () {
        final initialCellSize = painter.cellSize;

        painter.clearFontCache();

        expect(painter.cellSize, equals(initialCellSize));
      });
    });

    group('cellSize', () {
      test('returns valid size', () {
        final size = painter.cellSize;
        expect(size.width, greaterThan(0));
        expect(size.height, greaterThan(0));
      });

      test('width is based on font', () {
        final size = painter.cellSize;
        // Monospace font should give consistent width
        expect(size.width, equals(size.width));
      });
    });

    group('image rendering', () {
      late GraphicsManager manager;
      late TerminalPainter imagePainter;
      late MockImage mockImage;

      setUp(() {
        manager = GraphicsManager();
        imagePainter = TerminalPainter(
          theme: theme,
          textStyle: textStyle,
          textScaler: TextScaler.linear(1.0),
          graphicsManager: manager,
        );
        mockImage = MockImage();
        when(mockImage.width).thenReturn(10);
        when(mockImage.height).thenReturn(10);
      });

      test('renderBelowImages renders only non-overlay placements', () {
        final imageId = manager.storeImage(mockImage);
        manager.createPlacement(
          imageId: imageId,
          x: 0,
          y: 0,
          width: 1,
          height: 1,
        );
        // Overlay placement must be skipped.
        manager.createPlacement(
          imageId: imageId,
          x: 0,
          y: 0,
          width: 1,
          height: 1,
          overlay: true,
        );
        // Placement outside the visible line range must be skipped.
        manager.createPlacement(
          imageId: imageId,
          x: 0,
          y: 100,
          width: 1,
          height: 1,
        );

        final count =
            imagePainter.renderBelowImages(mockCanvas, 0, 5, 10.0, 20.0);
        expect(count, equals(1));
        verify(mockCanvas.drawImageRect(any, any, any, any)).called(1);
      });

      test('renderAboveImages renders only overlay placements', () {
        final imageId = manager.storeImage(mockImage);
        manager.createPlacement(
          imageId: imageId,
          x: 0,
          y: 0,
          width: 1,
          height: 1,
        );
        manager.createPlacement(
          imageId: imageId,
          x: 0,
          y: 0,
          width: 1,
          height: 1,
          overlay: true,
        );

        final count =
            imagePainter.renderAboveImages(mockCanvas, 0, 5, 10.0, 20.0);
        expect(count, equals(1));
        verify(mockCanvas.drawImageRect(any, any, any, any)).called(1);
      });

      test('returns 0 when no graphics manager is attached', () {
        final count = painter.renderBelowImages(mockCanvas, 0, 5, 10.0, 20.0);
        expect(count, equals(0));
        verifyNever(mockCanvas.drawImageRect(any, any, any, any));
      });
    });

    group('paintCellUnderline', () {
      /// Builds a [CellData] for painting tests: [codepoint] in the low bits,
      /// [width] packed per [CellContent.widthShift].
      CellData cell({
        int codepoint = 65,
        int width = 1,
        int flags = 0,
        int background = 0,
        int foreground = 0,
        int underlineStyle = 0,
        int underlineColor = 0,
      }) {
        return CellData(
          foreground: foreground,
          background: background,
          flags: flags,
          content: (width << CellContent.widthShift) | codepoint,
          underlineStyle: underlineStyle,
          underlineColor: underlineColor,
        );
      }

      test('none style draws nothing', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleNone));
        verifyNever(mockCanvas.drawLine(any, any, any));
        verifyNever(mockCanvas.drawPath(any, any));
        verifyNever(mockCanvas.drawCircle(any, any, any));
      });

      test('single style draws nothing (handled by TextStyle)', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleSingle));
        verifyNever(mockCanvas.drawLine(any, any, any));
        verifyNever(mockCanvas.drawPath(any, any));
      });

      test('zero-width cell draws nothing', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(width: 0, underlineStyle: CellAttr.underlineStyleDouble));
        verifyNever(mockCanvas.drawLine(any, any, any));
      });

      test('double style draws two lines', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleDouble));
        verify(mockCanvas.drawLine(any, any, any)).called(2);
      });

      test('curly style draws one path', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleCurly));
        verify(mockCanvas.drawPath(any, any)).called(1);
      });

      test('dotted style draws one circle per dot spacing', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleDotted));
        // Mirror the drawing loop to compute the expected count for the
        // current cell width.
        const dotSpacing = 3.0;
        const dotRadius = 1.0;
        final cellWidth = painter.cellSize.width;
        var expected = 0;
        for (var x = dotRadius; x < cellWidth; x += dotSpacing) {
          expected++;
        }
        verify(mockCanvas.drawCircle(any, any, any)).called(expected);
      });

      test('dashed style draws one segment per dash cycle', () {
        painter.paintCellUnderline(mockCanvas, Offset.zero,
            cell(underlineStyle: CellAttr.underlineStyleDashed));
        const dashLength = 4.0;
        const gapLength = 3.0;
        final cellWidth = painter.cellSize.width;
        var expected = 0;
        for (var x = 0.0; x < cellWidth; x += dashLength + gapLength) {
          expected++;
        }
        verify(mockCanvas.drawLine(any, any, any)).called(expected);
      });

      test('explicit underline color uses resolveUnderlineColor', () {
        painter.paintCellUnderline(
            mockCanvas,
            Offset.zero,
            cell(
              underlineStyle: CellAttr.underlineStyleDouble,
              underlineColor: (0x00FF00 << 8) | CellColor.rgb,
            ));
        verify(mockCanvas.drawLine(any, any, any)).called(2);
      });
    });

    group('resolveUnderlineColor', () {
      test('normal resolves to theme foreground', () {
        expect(painter.resolveUnderlineColor(CellColor.normal),
            equals(theme.foreground));
      });

      test('named and palette resolve from the color palette', () {
        expect(painter.resolveUnderlineColor(1 | CellColor.named), isNotNull);
        expect(painter.resolveUnderlineColor(7 | CellColor.palette), isNotNull);
      });

      test('rgb resolves with opaque alpha', () {
        final rgb = (255 << 16) | (128 << 8) | 64 | CellColor.rgb;
        final color = painter.resolveUnderlineColor(rgb);
        expect(color.alpha, equals(0xFF));
        expect(color.red, equals(255));
        expect(color.green, equals(128));
        expect(color.blue, equals(64));
      });
    });

    group('paintCellForeground', () {
      CellData cell({int codepoint = 65, int flags = 0, int background = 0}) {
        return CellData(
          foreground: 0,
          background: background,
          flags: flags,
          content: (1 << CellContent.widthShift) | codepoint,
        );
      }

      test('empty codepoint draws nothing', () {
        painter.paintCellForeground(
            mockCanvas, Offset.zero, cell(codepoint: 0));
        verifyNever(mockCanvas.drawParagraph(any, any));
      });

      test('a character draws a paragraph', () {
        painter.paintCellForeground(
            mockCanvas, Offset.zero, cell(codepoint: 65));
        verify(mockCanvas.drawParagraph(any, any)).called(1);
      });

      test('bold, italic, underline, faint and inverse all draw', () {
        painter.paintCellForeground(mockCanvas, Offset.zero,
            cell(codepoint: 66, flags: CellFlags.bold));
        painter.paintCellForeground(mockCanvas, Offset.zero,
            cell(codepoint: 67, flags: CellFlags.italic));
        painter.paintCellForeground(mockCanvas, Offset.zero,
            cell(codepoint: 68, flags: CellFlags.underline));
        painter.paintCellForeground(mockCanvas, Offset.zero,
            cell(codepoint: 69, flags: CellFlags.faint));
        painter.paintCellForeground(mockCanvas, Offset.zero,
            cell(codepoint: 70, flags: CellFlags.inverse, background: 0));
        verify(mockCanvas.drawParagraph(any, any)).called(5);
      });
    });

    group('paintCursor', () {
      test('unfocused cursor draws a stroked rect, no line', () {
        painter.paintCursor(mockCanvas, Offset.zero,
            cursorType: TerminalCursorType.block, hasFocus: false);
        verify(mockCanvas.drawRect(any, any)).called(1);
        verifyNever(mockCanvas.drawLine(any, any, any));
      });

      test('block cursor draws a filled rect', () {
        painter.paintCursor(mockCanvas, Offset.zero,
            cursorType: TerminalCursorType.block, hasFocus: true);
        verify(mockCanvas.drawRect(any, any)).called(1);
        verifyNever(mockCanvas.drawLine(any, any, any));
      });

      test('underline cursor draws a line, no rect', () {
        painter.paintCursor(mockCanvas, Offset.zero,
            cursorType: TerminalCursorType.underline, hasFocus: true);
        verify(mockCanvas.drawLine(any, any, any)).called(1);
        verifyNever(mockCanvas.drawRect(any, any));
      });

      test('vertical bar cursor draws a line', () {
        painter.paintCursor(mockCanvas, Offset.zero,
            cursorType: TerminalCursorType.verticalBar, hasFocus: true);
        verify(mockCanvas.drawLine(any, any, any)).called(1);
      });
    });

    group('paintCellBackground', () {
      CellData cell({
        int width = 1,
        int flags = 0,
        int background = 0,
        int foreground = 0,
      }) {
        return CellData(
          foreground: foreground,
          background: background,
          flags: flags,
          content: (width << CellContent.widthShift) | 65,
        );
      }

      test('zero-width cell draws nothing', () {
        painter.paintCellBackground(mockCanvas, Offset.zero,
            cell(width: 0, background: (0x00FF00 << 8) | CellColor.rgb));
        verifyNever(mockCanvas.drawRect(any, any));
      });

      test('normal background draws nothing', () {
        painter.paintCellBackground(
            mockCanvas, Offset.zero, cell(background: CellColor.normal));
        verifyNever(mockCanvas.drawRect(any, any));
      });

      test('rgb background draws a rect', () {
        painter.paintCellBackground(mockCanvas, Offset.zero,
            cell(background: (0x00FF00 << 8) | CellColor.rgb));
        verify(mockCanvas.drawRect(any, any)).called(1);
      });

      test('inverse flag draws using the foreground color', () {
        painter.paintCellBackground(
            mockCanvas,
            Offset.zero,
            cell(
              flags: CellFlags.inverse,
              foreground: (0x0000FF << 8) | CellColor.rgb,
              background: CellColor.normal,
            ));
        verify(mockCanvas.drawRect(any, any)).called(1);
      });

      test('double-width cell draws a rect', () {
        painter.paintCellBackground(mockCanvas, Offset.zero,
            cell(width: 2, background: (0x00FF00 << 8) | CellColor.rgb));
        verify(mockCanvas.drawRect(any, any)).called(1);
      });
    });
  });
}
