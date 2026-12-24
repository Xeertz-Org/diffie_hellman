import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/der_integer.dart';
import 'package:diffie_hellman/src/base/der_reader.dart';
import 'package:diffie_hellman/src/keys/dh_key_encoding.dart';
import 'package:diffie_hellman/src/spec/codec/dh_parameter_codec.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';

abstract class DhKeyEncodingStrategy {
  const DhKeyEncodingStrategy();

  String get oidString;

  List<int> get oidComponents => oidString.split('.').map(int.parse).toList();

  bool supports(DhParameter parameter);

  ASN1Sequence encodeParameters(DhParameter parameter);

  DhParameter decodeParameters(DerReader parameters);
}

DhKeyEncodingStrategy strategyForEncoding(DhKeyEncoding encoding) =>
    switch (encoding) {
      DhKeyEncoding.pkcs3 => const Pkcs3DhKeyEncodingStrategy(),
      DhKeyEncoding.x942 => const X942DhKeyEncodingStrategy(),
    };

final class Pkcs3DhKeyEncodingStrategy extends DhKeyEncodingStrategy {
  static const String oidStringValue = '1.2.840.113549.1.3.1';

  const Pkcs3DhKeyEncodingStrategy();

  @override
  String get oidString => oidStringValue;

  @override
  bool supports(DhParameter parameter) => parameter.supportsPkcs3;

  @override
  ASN1Sequence encodeParameters(DhParameter parameter) =>
      DhParameterCodec().asn1Encode(parameter);

  @override
  DhParameter decodeParameters(DerReader parameters) =>
      DhParameterCodec().readFields(parameters);
}

final class X942DhKeyEncodingStrategy extends DhKeyEncodingStrategy {
  static const String oidStringValue = '1.2.840.10046.2.1';

  const X942DhKeyEncodingStrategy();

  @override
  String get oidString => oidStringValue;

  @override
  bool supports(DhParameter parameter) => parameter.q != null;

  @override
  ASN1Sequence encodeParameters(DhParameter parameter) {
    if (!supports(parameter)) {
      throw UnsupportedError('X9.42 encoding requires a subgroup order q');
    }

    return ASN1Sequence()
      ..add(encodeDerInteger(parameter.p))
      ..add(encodeDerInteger(parameter.g))
      ..add(encodeDerInteger(parameter.q!));
  }

  @override
  DhParameter decodeParameters(DerReader parameters) {
    final p = parameters.integer();
    final g = parameters.integer();
    final q = parameters.integer();
    if (parameters.hasNext && parameters.nextTag == 2) {
      final j = parameters.integer();
      if (p != j * q + BigInt.one) {
        throw const FormatException('Invalid X9.42 subgroup factor');
      }
    }
    if (parameters.hasNext) {
      final validation = parameters.readSequence();
      validation.bitString();
      validation.integer(allowZero: true);
      validation.requireEnd();
    }
    parameters.requireEnd();
    return DhParameter.fromFields(p: p, g: g, q: q);
  }
}
