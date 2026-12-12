import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/der_reader.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key_encoding.dart';
import 'package:diffie_hellman/src/keys/dh_private_key.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

class DhPrivateKeyCodec extends DhKeyCodec<DhPrivateKey> {
  DhPrivateKeyCodec({super.encoding, super.legacy});

  @override
  String get beginDelimiter => '-----BEGIN PRIVATE KEY-----';

  @override
  String get endDelimiter => '-----END PRIVATE KEY-----';

  @override
  DhPrivateKeyCodec withEncoding(DhKeyEncoding encoding) =>
      DhPrivateKeyCodec(encoding: encoding);

  @override
  ASN1Sequence asn1Encode(DhPrivateKey key) {
    ASN1Sequence outerSequence = ASN1Sequence();

    ASN1OctetString privateKeyOctetString = ASN1OctetString(
      encodeKeyValue(key),
    );

    outerSequence.add(ASN1Integer(BigInt.zero));
    outerSequence.add(encodeAlgorithmIdentifier(key.parameter));
    outerSequence.add(privateKeyOctetString);

    return outerSequence;
  }

  @override
  DhPrivateKey asn1Decode(Uint8List derBytes) {
    final fields = DerReader.sequence(derBytes);
    if (fields.integer(allowZero: true) != BigInt.zero) {
      throw const FormatException('Unsupported private key version');
    }
    final (parameter, legacyBits) = decodeAlgorithmIdentifier(
      fields.readSequence(),
    );
    final payload = fields.read(4);
    if (fields.hasNext) fields.readAttributes();
    fields.requireEnd();
    if (legacyBits != null) {
      // The 1.x generator required an exact, byte-aligned bit length.
      if (payload.length * 8 != legacyBits || payload.first < 0x80) {
        throw const FormatException('Invalid legacy private length');
      }
      // For the named subgroup, g^q and every validated peer's y^q equal 1.
      // Reducing x preserves both the public value and the shared secret.
      final original = payload.toBigInt();
      final x = original % parameter.q!;
      if (x < BigInt.two) {
        throw const FormatException('Invalid legacy private value');
      }
      return DhPrivateKey(
        x,
        parameter: x == original ? parameter : parameter.copyWith(clearL: true),
      );
    }
    return DhPrivateKey(
      decodeKeyValue(payload, parameter.p),
      parameter: parameter,
    );
  }
}
