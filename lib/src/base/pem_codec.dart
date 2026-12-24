import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/pem_block.dart';
import 'package:meta/meta.dart';

abstract class PemCodec<T> {
  static const int maxPemLength = PemBlock.maxPemLength;

  @protected
  String get beginDelimiter;

  @protected
  String get endDelimiter;

  PemBlock get _block => PemBlock.delimiters(beginDelimiter, endDelimiter);

  String removeDelimiters(String encoded) => _block.removeDelimiters(encoded);

  String encode(T value) => _block.encode(asn1Encode(value).encodedBytes);

  T decode(String encoded) {
    try {
      return asn1Decode(_block.decode(encoded));
    } catch (_) {
      // Parser exceptions may retain the entire private PEM source.
      throw const FormatException('Invalid PEM encoding');
    }
  }

  ASN1Sequence asn1Encode(T value);

  T asn1Decode(Uint8List derBytes);
}
