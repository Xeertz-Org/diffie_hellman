import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/src/utils/extensions.dart';
import 'package:test/test.dart';

void main() {
  group('Test RandomExtension', () {
    test('rejects a zero bit length', () {
      expect(() => Random(1).nextBigInt(0), throwsArgumentError);
    });

    for (final bits in [1, 7, 8, 9, 256, 512, 1024, 2048, 4096, 4097]) {
      test('masks only the excess high bits of a $bits-bit value', () {
        final bytes = (bits + 7) ~/ 8;
        final reference = Random(42);
        var expected = BigInt.zero;
        for (int i = 0; i < bytes; i++) {
          expected = (expected << 8) | BigInt.from(reference.nextInt(256));
        }
        expect(Random(42).nextBigInt(bits), expected.toUnsigned(bits));
      });
    }
  });

  group('Unsigned big-endian integers', () {
    test('preserve byte order and high bits in slices and partial words', () {
      const sizes = [0, 1, 2, 3, 4, 5, 6, 7, 8, 31, 32, 33, 255, 257, 1024];
      for (final size in sizes) {
        final buffer = Uint8List(size + 2);
        final bytes = Uint8List.sublistView(buffer, 1, size + 1);
        for (int i = 0; i < size; i++) {
          bytes[i] = i < 4 ? 0xff : i % 256;
        }
        final expected = bytes.fold<BigInt>(
          BigInt.zero,
          (value, byte) => (value << 8) | BigInt.from(byte),
        );
        expect(bytes.toBigInt(), expected, reason: 'reading $size bytes');
        expect(
          expected.toBigEndianBytes(),
          bytes,
          reason: 'writing $size bytes',
        );
        final padded = Uint8List(size + 5)..setAll(5, bytes);
        expect(expected.toBigEndianBytes(length: padded.length), padded);
        expect(padded.toBigInt(), expected);
      }
    });

    test('reject negative values and widths that truncate the value', () {
      expect(() => (-BigInt.one).toBigEndianBytes(), throwsArgumentError);
      expect(
        () => BigInt.zero.toBigEndianBytes(length: -1),
        throwsArgumentError,
      );
      expect(
        () => (BigInt.one << 32).toBigEndianBytes(length: 4),
        throwsArgumentError,
      );
    });
  });
}
