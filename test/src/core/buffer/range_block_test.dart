import 'package:test/test.dart';
import 'package:kterm/kterm.dart';

void main() {
  group('BufferLineRange', () {
    test('toSegments() works', () {
      final range = BufferRangeBlock(CellOffset(10, 10), CellOffset(12, 12));
      final segments = range.toSegments().toList();

      expect(segments, hasLength(3));

      expect(segments[0].start, equals(10));
      expect(segments[0].end, equals(12));

      expect(segments[1].start, equals(10));
      expect(segments[1].end, equals(12));

      expect(segments[2].start, equals(10));
      expect(segments[2].end, 12);
    });

    test('toSegments() works with reversed range', () {
      final range = BufferRangeBlock(CellOffset(12, 12), CellOffset(10, 10));
      final segments = range.toSegments().toList();

      expect(segments, hasLength(3));

      expect(segments[0].start, equals(10));
      expect(segments[0].end, equals(12));

      expect(segments[1].start, equals(10));
      expect(segments[1].end, equals(12));

      expect(segments[2].start, equals(10));
      expect(segments[2].end, 12);
    });

    test('contains() works', () {
      final range = BufferRangeBlock(CellOffset(10, 10), CellOffset(10, 12));

      expect(range.contains(CellOffset(10, 10)), isTrue);
      expect(range.contains(CellOffset(10, 11)), isTrue);
      expect(range.contains(CellOffset(10, 12)), isTrue);

      expect(range.contains(CellOffset(10, 9)), isFalse);
      expect(range.contains(CellOffset(10, 13)), isFalse);
    });

    test('contains() works with reversed range', () {
      final range = BufferRangeBlock(CellOffset(10, 12), CellOffset(10, 10));

      expect(range.contains(CellOffset(10, 10)), isTrue);
      expect(range.contains(CellOffset(10, 11)), isTrue);
      expect(range.contains(CellOffset(10, 12)), isTrue);

      expect(range.contains(CellOffset(10, 9)), isFalse);
      expect(range.contains(CellOffset(10, 13)), isFalse);
    });

    test('merge() works', () {
      final range1 = BufferRangeBlock(CellOffset(10, 10), CellOffset(10, 12));
      final range2 = BufferRangeBlock(CellOffset(10, 13), CellOffset(10, 15));

      final merged = range1.merge(range2);

      expect(merged.begin, equals(CellOffset(10, 10)));
      expect(merged.end, equals(CellOffset(10, 15)));
    });

    test('merge() works with reversed range', () {
      final range1 = BufferRangeBlock(CellOffset(10, 12), CellOffset(10, 10));
      final range2 = BufferRangeBlock(CellOffset(10, 13), CellOffset(10, 15));

      final merged = range1.merge(range2);

      expect(merged.begin, equals(CellOffset(10, 10)));
      expect(merged.end, equals(CellOffset(10, 15)));
    });

    test('extend() works', () {
      final range = BufferRangeBlock(CellOffset(10, 10), CellOffset(10, 12));

      final extended = range.extend(CellOffset(10, 13));

      expect(extended.begin, equals(CellOffset(10, 10)));
      expect(extended.end, equals(CellOffset(10, 13)));
    });

    test('extend() works with reversed range', () {
      final range = BufferRangeBlock(CellOffset(10, 12), CellOffset(10, 10));

      final extended = range.extend(CellOffset(10, 13));

      expect(extended.begin, equals(CellOffset(10, 10)));
      expect(extended.end, equals(CellOffset(10, 13)));
    });

    test('extend() works with reversed range and reversed extend', () {
      final range = BufferRangeBlock(CellOffset(10, 12), CellOffset(10, 10));

      final extended = range.extend(CellOffset(10, 9));

      expect(extended.begin, equals(CellOffset(10, 9)));
      expect(extended.end, equals(CellOffset(10, 12)));
    });

    test('== works for equal, different and unrelated objects', () {
      final a = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 4));
      final b = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 4));
      final c = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 5));

      expect(a, equals(a));
      expect(a, equals(b));
      expect(b, equals(a));
      expect(a, isNot(equals(c)));
      expect(a, isNot(equals(42)));
      // A different subclass with the same offsets is not a BufferRangeBlock.
      expect(a,
          isNot(equals(BufferRangeLine(CellOffset(1, 2), CellOffset(3, 4)))));
    });

    test('hashCode is consistent for equal ranges', () {
      final a = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 4));
      final b = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 4));

      expect(a.hashCode, equals(b.hashCode));
    });

    test('toString describes the block', () {
      final range = BufferRangeBlock(CellOffset(1, 2), CellOffset(3, 4));

      expect(range.toString(),
          equals('Block Range(CellOffset(1, 2), CellOffset(3, 4))'));
    });

    test('collapsed constructor sets end to begin', () {
      final range = BufferRangeBlock.collapsed(CellOffset(7, 8));

      expect(range.begin, equals(CellOffset(7, 8)));
      expect(range.end, equals(CellOffset(7, 8)));
      expect(range.isCollapsed, isTrue);
      expect(range.isNormalized, isTrue);
    });

    test('isNormalized follows top-left/bottom-right corner rule', () {
      // Top-left to bottom-right: normalized.
      expect(BufferRangeBlock(CellOffset(1, 1), CellOffset(5, 3)).isNormalized,
          isTrue);
      // Same x on the same row: normalized.
      expect(BufferRangeBlock(CellOffset(2, 4), CellOffset(2, 4)).isNormalized,
          isTrue);
      // begin right of end on the same row: not normalized.
      expect(BufferRangeBlock(CellOffset(5, 1), CellOffset(1, 1)).isNormalized,
          isFalse);
      // begin below end: not normalized.
      expect(BufferRangeBlock(CellOffset(1, 5), CellOffset(1, 1)).isNormalized,
          isFalse);
    });

    test('normalized returns this when already normalized', () {
      final range = BufferRangeBlock(CellOffset(1, 1), CellOffset(5, 3));

      expect(identical(range.normalized, range), isTrue);
    });

    test('normalized swaps corners of a reversed block', () {
      final range = BufferRangeBlock(CellOffset(5, 3), CellOffset(1, 1));

      final normalized = range.normalized;

      expect(normalized.begin, equals(CellOffset(1, 1)));
      expect(normalized.end, equals(CellOffset(5, 3)));
      expect(normalized.isNormalized, isTrue);
    });

    test('merge() grows the block on all sides', () {
      final range = BufferRangeBlock(CellOffset(3, 3), CellOffset(5, 5));

      // Extends right, down and (via extend on begin) left/up.
      final merged =
          range.merge(BufferRangeBlock(CellOffset(1, 1), CellOffset(9, 7)));

      expect(merged.begin, equals(CellOffset(1, 1)));
      expect(merged.end, equals(CellOffset(9, 7)));
    });

    test('merge() with a contained range keeps the block', () {
      final range = BufferRangeBlock(CellOffset(0, 0), CellOffset(10, 10));

      final merged =
          range.merge(BufferRangeBlock(CellOffset(2, 2), CellOffset(4, 4)));

      expect(merged.begin, equals(CellOffset(0, 0)));
      expect(merged.end, equals(CellOffset(10, 10)));
    });
  });
}
