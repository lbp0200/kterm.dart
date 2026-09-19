import 'package:flutter_test/flutter_test.dart';
import 'package:kterm/src/core/tabs.dart';

void main() {
  group('TabStops', () {
    test('has default tab stops after created', () {
      final tabStops = TabStops();

      expect(tabStops.isSetAt(0), true);
      expect(tabStops.isSetAt(1), false);
      expect(tabStops.isSetAt(7), false);
      expect(tabStops.isSetAt(8), true);
      expect(tabStops.isSetAt(9), false);
      expect(tabStops.isSetAt(15), false);
      expect(tabStops.isSetAt(16), true);
    });
  });

  group('TabStops.find()', () {
    test('includes start', () {
      final tabStops = TabStops();
      expect(tabStops.find(0, 10), 0);
    });

    test('excludes end', () {
      final tabStops = TabStops();
      expect(tabStops.find(0, 8), 0);
      expect(tabStops.find(1, 9), 8);
    });

    test('finds stop set by setAt', () {
      final tabStops = TabStops();
      tabStops.setAt(5);
      expect(tabStops.isSetAt(5), true);
      expect(tabStops.find(1, 9), 5);
    });

    test('returns null when no stop in range', () {
      final tabStops = TabStops();
      tabStops.clearAll();
      expect(tabStops.find(0, 80), isNull);
    });

    test('returns null when start >= end', () {
      final tabStops = TabStops();
      expect(tabStops.find(5, 5), isNull);
      expect(tabStops.find(10, 5), isNull);
    });
  });

  group('TabStops.setAt()', () {
    test('sets a tab stop at index', () {
      final tabStops = TabStops();
      tabStops.clearAll();
      tabStops.setAt(3);
      expect(tabStops.isSetAt(3), true);
    });

    test('ignores negative index', () {
      final tabStops = TabStops();
      tabStops.setAt(-1);
      expect(tabStops.isSetAt(0), true); // default unaffected
    });

    test('ignores out-of-range index', () {
      final tabStops = TabStops();
      tabStops.setAt(2000); // > 1024 max
      expect(tabStops.isSetAt(2000), false);
    });
  });

  group('TabStops.clearAt()', () {
    test('clears a tab stop at index', () {
      final tabStops = TabStops();
      tabStops.clearAt(8);
      expect(tabStops.isSetAt(8), false);
    });

    test('ignores negative index', () {
      final tabStops = TabStops();
      tabStops.clearAt(-1);
      expect(tabStops.isSetAt(0), true); // unaffected
    });
  });

  group('TabStops.clearAll()', () {
    test('removes all tab stops', () {
      final tabStops = TabStops();
      tabStops.clearAll();
      expect(tabStops.isSetAt(0), false);
      expect(tabStops.isSetAt(8), false);
      expect(tabStops.isSetAt(16), false);
    });
  });

  group('TabStops.reset()', () {
    test('restores default 8-column intervals', () {
      final tabStops = TabStops();
      tabStops.clearAll();
      tabStops.setAt(3);

      tabStops.reset();

      expect(tabStops.isSetAt(0), true);
      expect(tabStops.isSetAt(3), false); // custom cleared
      expect(tabStops.isSetAt(8), true);
      expect(tabStops.isSetAt(16), true);
    });
  });
}
