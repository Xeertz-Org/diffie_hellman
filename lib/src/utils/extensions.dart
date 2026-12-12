import 'dart:math';
import 'dart:typed_data';

extension RandomExtension on Random {
  BigInt nextBigInt(int bitLength) {
    if (bitLength <= 0) {
      throw ArgumentError.value(bitLength, 'bitLength', 'Must be positive');
    }

    int bytesLength = (bitLength + 7) >> 3;
    int excessBits = bytesLength * 8 - bitLength;
    final bytes = Uint8List(bytesLength);
    for (int i = 0; i < bytesLength; i++) {
      bytes[i] = nextInt(256);
    }
    bytes[0] &= 0xff >> excessBits;
    return bytes.toBigInt();
  }
}

// Combine balanced blocks to avoid copying a growing BigInt for each byte.
// Split at a 32-bit word boundary so every word is exact on the web too.
const int _blockBytes = 32;
int _lowHalfBytes(int length) => (length ~/ 8) * 4;

extension Uint8ListExtension on Uint8List {
  BigInt toBigInt() => _read(ByteData.sublistView(this), 0, length);

  static BigInt _read(ByteData data, int offset, int count) {
    if (count > _blockBytes) {
      final low = _lowHalfBytes(count);
      final high = count - low;
      return (_read(data, offset, high) << (low * 8)) |
          _read(data, offset + high, low);
    }
    final end = offset + count;
    BigInt result = BigInt.zero;
    while (offset + 4 <= end) {
      result = (result << 32) | BigInt.from(data.getUint32(offset));
      offset += 4;
    }
    while (offset < end) {
      result = (result << 8) | BigInt.from(data.getUint8(offset++));
    }
    return result;
  }
}

extension BigIntExtension on BigInt {
  static final BigInt _wordMask = BigInt.from(0xffffffff);

  Uint8List toBigEndianBytes({int? length}) {
    if (isNegative) {
      throw ArgumentError.value(this, 'value', 'Must not be negative');
    }

    final minimumLength = (bitLength + 7) >> 3;
    final bytesLength = length ?? minimumLength;
    if (bytesLength < minimumLength) {
      throw ArgumentError.value(
        length,
        'length',
        'Must fit the encoded integer',
      );
    }

    final data = ByteData(bytesLength);
    _write(data, 0, bytesLength, this);
    return data.buffer.asUint8List();
  }

  static void _write(ByteData data, int offset, int count, BigInt remaining) {
    if (count > _blockBytes) {
      final low = _lowHalfBytes(count);
      final high = count - low;
      _write(data, offset, high, remaining >> (low * 8));
      _write(data, offset + high, low, remaining.toUnsigned(low * 8));
      return;
    }
    int end = offset + count;
    while (end - offset >= 4) {
      end -= 4;
      data.setUint32(end, (remaining & _wordMask).toInt());
      remaining >>= 32;
    }
    int high = remaining.toInt();
    while (end > offset) {
      data.setUint8(--end, high & 0xff);
      high >>= 8;
    }
  }
}
