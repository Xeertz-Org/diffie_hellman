import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/src/base/der_integer.dart';
import 'package:diffie_hellman/src/base/der_reader.dart';
import 'package:diffie_hellman/src/base/pem_codec.dart';
import 'package:diffie_hellman/src/groups/dh_group.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_encoding_strategy.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';
import 'package:diffie_hellman/src/keys/dh_key_encoding.dart';
import 'package:diffie_hellman/src/spec/codec/dh_parameter_codec.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';
import 'package:meta/meta.dart';

abstract class DhKeyCodec<T extends DhKey> extends PemCodec<T> {
  static const String oIdString = Pkcs3DhKeyEncodingStrategy.oidStringValue;
  static final List<int> oId = oIdString.split('.').map(int.parse).toList();

  final DhKeyEncoding encoding;

  final bool legacy;
  DhKeyCodec({this.encoding = DhKeyEncoding.pkcs3, this.legacy = false});

  @protected
  DhKeyCodec<T> withEncoding(DhKeyEncoding encoding);

  String encodeKey(DhKey key, DhKeyEncoding encoding) =>
      withEncoding(encoding).encode(key as T);

  bool supportsKeyEncoding(DhKey key, DhKeyEncoding encoding) =>
      strategyForEncoding(encoding).supports(key.parameter);

  @protected
  ASN1Sequence encodeAlgorithmIdentifier(DhParameter parameter) {
    DhKeyEncodingStrategy strategy = strategyForEncoding(encoding);
    if (!strategy.supports(parameter)) {
      throw UnsupportedError(
        '${encoding.name} cannot represent these parameters. X9.42 carries q.',
      );
    }

    return ASN1Sequence()
      ..add(ASN1ObjectIdentifier(strategy.oidComponents))
      ..add(strategy.encodeParameters(parameter));
  }

  @protected
  (DhParameter, int?) decodeAlgorithmIdentifier(DerReader fields) {
    final id = fields.oid();
    final parameters = fields.readSequence();
    fields.requireEnd();
    for (final format in DhKeyEncoding.values) {
      final strategy = strategyForEncoding(format);
      final expected = ASN1ObjectIdentifier(
        strategy.oidComponents,
      ).valueBytes();
      if (id.length == expected.length &&
          _sameOid(id, expected) &&
          (!legacy || format == DhKeyEncoding.pkcs3)) {
        if (legacy) return _legacyParameters(parameters);
        return (strategy.decodeParameters(parameters), null);
      }
    }
    throw const FormatException('Unsupported key algorithm');
  }

  // Only these 1.x generation policies could produce x >= q by default.
  // Keep the original bit count for checking the private payload.
  static (DhParameter, int?) _legacyParameters(DerReader fields) {
    final (p, g, length) = DhParameterCodec().readComponents(fields);
    final group = findKnownGroup(p, g);
    switch (group) {
      // 1.1.0–1.1.2 used a fixed 2048-bit exponent even for smaller groups.
      // ignore: deprecated_member_use_from_same_package
      case DhGroup.g1 || DhGroup.g2 || DhGroup.g5 || DhGroup.g14
          when length == 2048:
        return (DhParameter.fromFields(p: p, g: g), length);
      // 1.1.3–1.4.0 sampled the entire top half of this bit width.
      // ignore: deprecated_member_use_from_same_package
      case DhGroup.g22 || DhGroup.g23 || DhGroup.g24
          when length == group!.parameter.q!.bitLength:
        return (DhParameter.fromFields(p: p, g: g, l: length), length);
      default:
        return (DhParameter.fromFields(p: p, g: g, l: length), null);
    }
  }

  static bool _sameOid(List<int> a, List<int> b) {
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @protected
  Uint8List encodeKeyValue(DhKey key, {bool unsigned = false}) {
    final value = key.value;
    if (value <= BigInt.zero || value >= key.parameter.p) {
      throw ArgumentError('Key value is outside the supported range');
    }
    return unsigned
        ? value.toBigEndianBytes()
        : encodeDerInteger(value).encodedBytes;
  }

  @protected
  BigInt decodeKeyValue(Uint8List bytes, BigInt modulus) {
    late final BigInt value;
    if (legacy) {
      if (bytes.length > (modulus.bitLength + 7) ~/ 8) {
        throw const FormatException('Key too large');
      }
      value = bytes.toBigInt();
    } else {
      final field = DerReader(bytes);
      value = field.integer();
      field.requireEnd();
    }
    if (value <= BigInt.zero || value >= modulus) {
      throw const FormatException('Invalid key value');
    }
    return value;
  }
}
