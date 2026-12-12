import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/der_integer.dart';
import 'package:diffie_hellman/src/base/der_reader.dart';
import 'package:diffie_hellman/src/base/pem_codec.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:meta/meta.dart';

class DhParameterCodec extends PemCodec<DhParameter> {
  @override
  @protected
  String get beginDelimiter => '-----BEGIN DH PARAMETERS-----';

  @override
  @protected
  String get endDelimiter => '-----END DH PARAMETERS-----';

  @override
  ASN1Sequence asn1Encode(DhParameter parameter) {
    if (!parameter.supportsPkcs3) {
      throw UnsupportedError(
        'PKCS#3 cannot preserve a custom subgroup order. Use X9.42 key PEM.',
      );
    }
    var asn1Sequence = ASN1Sequence();

    asn1Sequence.add(encodeDerInteger(parameter.p));
    asn1Sequence.add(encodeDerInteger(parameter.g));
    if (parameter.l != null) {
      asn1Sequence.add(ASN1Integer(BigInt.from(parameter.l!)));
    }

    return asn1Sequence;
  }

  @override
  DhParameter asn1Decode(Uint8List derBytes) =>
      readFields(DerReader.sequence(derBytes));

  DhParameter readFields(DerReader fields) {
    final (p, g, length) = readComponents(fields);
    return DhParameter.fromFields(p: p, g: g, l: length);
  }

  (BigInt, BigInt, int?) readComponents(DerReader fields) {
    final p = fields.integer();
    final g = fields.integer();
    final length = fields.hasNext ? fields.integer() : null;
    fields.requireEnd();
    if (length != null && length > BigInt.from(DhParameter.maxModulusBits)) {
      throw const FormatException('Invalid private length');
    }
    return (p, g, length?.toInt());
  }
}
