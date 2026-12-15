import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:kterm/src/core/graphics_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  img.Image makeFrame(int r, int g, int b, {int duration = 0}) {
    return img.Image(width: 2, height: 2)
      ..clear(img.ColorRgba8(r, g, b, 255))
      ..frameDuration = duration;
  }

  group('GraphicsManager.storeGif', () {
    test('stores a static GIF as a ui.Image', () async {
      final data = img.encodeGif(makeFrame(255, 0, 0));
      final manager = GraphicsManager();

      final id = await manager.storeGif(data);

      expect(manager.getFrameCount(id), equals(1));
      expect(manager.getFrameDelay(id), isNull);
      expect(manager.advanceFrame(id), isFalse);
      final image = manager.getImage(id)!;
      expect(image.width, equals(2));
      expect(image.height, equals(2));
    });

    test('stores an animated GIF with frame delays and wraps frames', () async {
      final first = makeFrame(255, 0, 0, duration: 50);
      first.addFrame(makeFrame(0, 255, 0));
      final data = img.encodeGif(first);
      final manager = GraphicsManager();

      final id = await manager.storeGif(data);

      expect(manager.getFrameCount(id), equals(2));
      expect(manager.getCurrentFrameIndex(id), equals(0));
      expect(manager.getFrameDelay(id), equals(50));
      expect(manager.advanceFrame(id), isTrue);
      expect(manager.getCurrentFrameIndex(id), equals(1));
      // Frame duration 0 falls back to the 100ms default.
      expect(manager.getFrameDelay(id), equals(100));
      expect(manager.advanceFrame(id), isTrue);
      expect(manager.getCurrentFrameIndex(id), equals(0));
    });

    test('throws on invalid GIF data', () async {
      final manager = GraphicsManager();
      await expectLater(
        manager.storeGif(Uint8List.fromList([1, 2, 3])),
        throwsException,
      );
    });
  });

  group('GraphicsManager animation state cleanup', () {
    test('clear() resets current frame indices', () async {
      final first = makeFrame(255, 0, 0, duration: 50);
      first.addFrame(makeFrame(0, 255, 0));
      final manager = GraphicsManager();
      final id = await manager.storeGif(img.encodeGif(first));
      expect(manager.advanceFrame(id), isTrue);
      expect(manager.getCurrentFrameIndex(id), equals(1));

      manager.clear();

      expect(manager.getCurrentFrameIndex(id), equals(0));
    });

    test('removeImage() drops current frame index', () async {
      final first = makeFrame(255, 0, 0, duration: 50);
      first.addFrame(makeFrame(0, 255, 0));
      final manager = GraphicsManager();
      final id = await manager.storeGif(img.encodeGif(first));
      expect(manager.advanceFrame(id), isTrue);

      manager.removeImage(id);

      expect(manager.getCurrentFrameIndex(id), equals(0));
    });
  });
}
