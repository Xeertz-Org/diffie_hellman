import 'dart:typed_data';

import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

/// Reads the definite-length DER fields used in DH keys without parsing opaque
/// strings as nested structures. Every container is bounded by its parent.
final class DerReader {
  static const int maxBytes = 12 * 1024;
  static const int _maxAttributeDepth = 16;
  final Uint8List _bytes;
  int _position = 0;

  DerReader(this._bytes) {
    if (_bytes.length > maxBytes) throw const FormatException('DER too large');
  }

  static DerReader sequence(Uint8List bytes) {
    final outer = DerReader(bytes);
    final fields = outer.readSequence();
    outer.requireEnd();
    return fields;
  }

  bool get hasNext => _position < _bytes.length;
  int get nextTag => _bytes[_position];

  void requireEnd() {
    if (hasNext) throw const FormatException('Unexpected trailing field');
  }

  DerReader readSequence() => DerReader(read(0x30));

  Uint8List read([int? expectedTag]) {
    if (!hasNext) throw const FormatException('Missing DER field');
    final tag = _bytes[_position++];
    if (expectedTag != null && tag != expectedTag) {
      throw const FormatException('Unexpected DER tag');
    }
    if (tag == 0) throw const FormatException('Invalid DER tag');
    if ((tag & 31) == 31) {
      if (!hasNext || nextTag == 0x80 || nextTag < 31) {
        throw const FormatException('Invalid extended tag');
      }
      while (hasNext && (nextTag & 0x80) != 0) {
        _position++;
      }
      if (!hasNext) throw const FormatException('Truncated extended tag');
      _position++;
    }
    if (!hasNext) throw const FormatException('Missing DER length');
    int length = _bytes[_position++];
    if (length >= 128) {
      final count = length - 128;
      if (count < 1 ||
          count > 2 ||
          _position + count > _bytes.length ||
          nextTag == 0) {
        throw const FormatException('Invalid DER length');
      }
      length = 0;
      for (int i = 0; i < count; i++) {
        length = (length << 8) | _bytes[_position++];
      }
      if (length < 128) throw const FormatException('Nonminimal DER length');
    }
    final start = _position;
    if (length > _bytes.length - start) {
      throw const FormatException('Truncated DER');
    }
    _position += length;
    return Uint8List.sublistView(_bytes, start, _position);
  }

  BigInt integer({bool allowZero = false}) {
    final value = read(2);
    if (value.isEmpty ||
        value[0] >= 128 ||
        (value.length > 1 && value[0] == 0 && value[1] < 128) ||
        value.length - (value[0] == 0 ? 1 : 0) >
            (DhParameter.maxModulusBits + 7) ~/ 8) {
      throw const FormatException('Invalid DH integer');
    }
    final n = value.toBigInt();
    if (!allowZero && n == BigInt.zero) {
      throw const FormatException('Expected positive integer');
    }
    return n;
  }

  Uint8List bitString({bool aligned = false}) {
    final bytes = read(3);
    if (bytes.isEmpty ||
        bytes[0] > 7 ||
        (aligned && bytes[0] != 0) ||
        (bytes[0] != 0 &&
            (bytes.length == 1 || (bytes.last & ((1 << bytes[0]) - 1)) != 0))) {
      throw const FormatException('Invalid bit string');
    }
    return Uint8List.sublistView(bytes, 1);
  }

  Uint8List oid() {
    final bytes = read(6);
    if (bytes.isEmpty || bytes.last >= 128) {
      throw const FormatException('Invalid OID');
    }
    bool start = true;
    for (final byte in bytes) {
      if (start && byte == 128) throw const FormatException('Nonminimal OID');
      start = byte < 128;
    }
    return bytes;
  }

  /// PrivateKeyInfo.attributes is an implicitly tagged SET OF Attribute.
  void readAttributes() {
    final attributes = DerReader(read(0xa0));
    attributes._readSorted(() {
      final attribute = attributes.readSequence();
      attribute.oid();
      final values = DerReader(attribute.read(0x31));
      if (!values.hasNext) {
        throw const FormatException('Missing attribute value');
      }
      values._readSorted(() => values._skipAttributeValue(0));
      attribute.requireEnd();
    });
  }

  void _skipAttributeValue(int depth) {
    if (depth > _maxAttributeDepth) {
      throw const FormatException('Attribute nesting too deep');
    }
    final constructed = (nextTag & 0x20) != 0;
    final value = read();
    if (constructed) {
      final children = DerReader(value);
      while (children.hasNext) {
        children._skipAttributeValue(depth + 1);
      }
    }
  }

  void _readSorted(void Function() readItem) {
    Uint8List? previous;
    while (hasNext) {
      final start = _position;
      readItem();
      final current = Uint8List.sublistView(_bytes, start, _position);
      if (previous != null && _compare(previous, current) > 0) {
        throw const FormatException('Unsorted DER set');
      }
      previous = current;
    }
  }

  static int _compare(Uint8List a, Uint8List b) {
    for (int i = 0; i < a.length && i < b.length; i++) {
      if (a[i] != b[i]) return a[i] - b[i];
    }
    return a.length - b.length;
  }
}
