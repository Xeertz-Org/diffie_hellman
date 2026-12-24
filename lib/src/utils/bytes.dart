import 'dart:typed_data';

/// Copy before using inputs together. A user-supplied List can change while
/// another input is read. Never include a key or byte in an exception.
Uint8List checkedBytes(
  List<int> input,
  String name, {
  int? length,
  int? maxLength,
  bool requireNonEmpty = false,
}) {
  final count = input.length;
  if (length != null && count != length) {
    throw ArgumentError('Expected $length bytes', name);
  }
  if (maxLength != null && count > maxLength) {
    throw ArgumentError('Expected at most $maxLength bytes', name);
  }
  if (requireNonEmpty && count == 0) {
    throw ArgumentError('Expected a non-empty label', name);
  }
  final result = Uint8List(count);
  copyBytes(input, result, name);
  return result;
}

/// Copy into a fixed-size destination without truncating out-of-range values.
void copyBytes(List<int> input, Uint8List destination, String name) {
  if (input is Uint8List) {
    destination.setAll(0, input);
    return;
  }
  for (var i = 0; i < destination.length; i++) {
    final byte = input[i];
    if (byte < 0 || byte > 255) {
      throw ArgumentError('Expected bytes in the range 0..255', name);
    }
    destination[i] = byte;
  }
}

int compareBytes(Uint8List a, Uint8List b) {
  for (var i = 0; i < a.length && i < b.length; i++) {
    if (a[i] != b[i]) return a[i].compareTo(b[i]);
  }
  return a.length.compareTo(b.length);
}

void checkDerivedLength(int length) {
  // RFC 5869 section 2.3 limits expansion to 255 SHA-256 blocks.
  const maximum = 255 * 32;
  if (length < 1 || length > maximum) {
    throw RangeError.range(length, 1, maximum, 'length');
  }
}

(Uint8List, Uint8List) checkedDirections(
  List<int> sendInfo,
  List<int> receiveInfo, {
  int? maxLength,
}) {
  Uint8List label(List<int> bytes, String name) =>
      checkedBytes(bytes, name, maxLength: maxLength, requireNonEmpty: true);
  final send = label(sendInfo, 'sendInfo');
  final receive = label(receiveInfo, 'receiveInfo');
  if (compareBytes(send, receive) == 0) {
    throw ArgumentError('Direction labels must differ', 'receiveInfo');
  }
  return (send, receive);
}
