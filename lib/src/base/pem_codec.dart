import 'dart:convert';
import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:meta/meta.dart';

abstract class PemCodec<T> {
  static const int maxPemLength = 16 * 1024;

  @protected
  String get beginDelimiter;

  @protected
  String get endDelimiter;

  String removeDelimiters(String encoded) {
    if (encoded.length > maxPemLength) {
      throw const FormatException('PEM too large');
    }
    int beginIndex = encoded.indexOf(beginDelimiter);
    int endIndex = encoded.indexOf(endDelimiter);
    if (beginIndex < 0 || endIndex < 0 || endIndex <= beginIndex) {
      throw FormatException('Invalid PEM delimiters');
    }

    String before = encoded.substring(0, beginIndex);
    String after = encoded.substring(endIndex + endDelimiter.length);
    if (before.trim().isNotEmpty || after.trim().isNotEmpty) {
      throw FormatException('Invalid PEM delimiters');
    }

    String body = encoded.substring(
      beginIndex + beginDelimiter.length,
      endIndex,
    );
    return body.replaceAll(RegExp(r'\s'), '');
  }

  String encode(T value) {
    String base64 = base64Encode(asn1Encode(value).encodedBytes);
    List<String> lines = [];
    for (int i = 0; i < base64.length; i += 64) {
      int end = i + 64;
      lines.add(base64.substring(i, end > base64.length ? base64.length : end));
    }

    return '$beginDelimiter\n${lines.join('\n')}\n$endDelimiter\n';
  }

  T decode(String encoded) {
    try {
      String encodedWithoutDelimiters = removeDelimiters(encoded);
      Uint8List derBytes = base64Decode(encodedWithoutDelimiters);
      if (base64Encode(derBytes) != encodedWithoutDelimiters) {
        throw const FormatException('Invalid Base64');
      }
      return asn1Decode(derBytes);
    } catch (_) {
      // Base64 and parser exceptions may retain the entire private PEM source.
      throw const FormatException('Invalid PEM encoding');
    }
  }

  ASN1Sequence asn1Encode(T value);

  T asn1Decode(Uint8List derBytes);
}
