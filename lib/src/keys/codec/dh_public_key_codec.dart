import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/der_reader.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key_encoding.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';

class DhPublicKeyCodec extends DhKeyCodec<DhPublicKey> {
  DhPublicKeyCodec({super.encoding, super.legacy});

  @override
  String get beginDelimiter => '-----BEGIN PUBLIC KEY-----';

  @override
  String get endDelimiter => '-----END PUBLIC KEY-----';

  @override
  DhPublicKeyCodec withEncoding(DhKeyEncoding encoding) =>
      DhPublicKeyCodec(encoding: encoding);

  @override
  ASN1Sequence asn1Encode(DhPublicKey key) {
    ASN1Sequence outerSequence = ASN1Sequence();

    ASN1BitString publicKeyBitString = ASN1BitString(
      encodeKeyValue(key, unsigned: legacy),
    );

    outerSequence.add(encodeAlgorithmIdentifier(key.parameter));
    outerSequence.add(publicKeyBitString);

    return outerSequence;
  }

  @override
  DhPublicKey asn1Decode(Uint8List derBytes) {
    final fields = DerReader.sequence(derBytes);
    final (parameter, _) = decodeAlgorithmIdentifier(fields.readSequence());
    final payload = fields.bitString(aligned: true);
    fields.requireEnd();
    return DhPublicKey(
      decodeKeyValue(payload, parameter.p),
      parameter: parameter,
    );
  }
}
