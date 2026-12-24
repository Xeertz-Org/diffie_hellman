import 'dart:math';

import 'package:diffie_hellman/src/utils/extensions.dart';

abstract class DhRandomGenerator {
  static BigInt generatePrivateValueWithLength(int length) {
    if (length < 2) throw ArgumentError('Private length must be at least 2');
    final lower = BigInt.one << (length - 1);
    return inRange(lower, lower << 1);
  }

  static BigInt generatePrivateValueFromP(BigInt p) {
    return generatePrivateValueBelow(p - BigInt.one);
  }

  static BigInt generatePrivateValueBelow(BigInt upperBound) =>
      inRange(BigInt.two, upperBound);

  /// Samples uniformly from `lower` (inclusive) to `upper` (exclusive), including non-power-of-two spans.
  static BigInt inRange(BigInt lower, BigInt upper) {
    final span = upper - lower;
    if (span <= BigInt.zero) throw ArgumentError('Empty sampling interval');
    if (span == BigInt.one) return lower;
    final random = Random.secure();
    final bits = (span - BigInt.one).bitLength;
    BigInt offset;
    do {
      offset = random.nextBigInt(bits);
    } while (offset >= span);
    return lower + offset;
  }
}
