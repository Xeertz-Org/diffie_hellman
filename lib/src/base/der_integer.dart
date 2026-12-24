import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

/// Encodes a nonnegative DH integer with the minimum signed width required by DER.
ASN1Object encodeDerInteger(BigInt value) {
  // Reserve one sign bit. The byte conversion supplies a leading zero only
  // when the most significant byte would otherwise indicate a negative value.
  final width = value.bitLength ~/ 8 + 1;
  return ASN1Object.preEncoded(
    INTEGER_TYPE,
    value.toBigEndianBytes(length: width),
  );
}
