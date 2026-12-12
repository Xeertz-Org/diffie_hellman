import 'dart:convert';
import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_encoding_strategy.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_codec.dart';
import 'package:diffie_hellman/src/keys/codec/dh_private_key_codec.dart';
import 'package:diffie_hellman/src/spec/codec/dh_parameter_codec.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';
import 'package:test/test.dart';

const String standardPrivateKeyPem =
    '-----BEGIN PRIVATE KEY-----'
    'MIICJgIBADCCARcGCSqGSIb3DQEDATCCAQgCggEBAIcjxlcFdybmHMukoDlQbpv7gnXQ'
    '58LfKITR+nZQbuRXeJCXHDm1sB40IrvRNzU1fGwlCjHpmdcV6NUEiD2T39xVFxX8p8+I'
    '80EKxopImraK2+Q9AKJKFOwyF7akwhggdRLg9lQ3oVLEhJdRRjRvX88gT77kiYOWnjVd'
    'WSs7/94dJrWDLxRKSbdt3C2T7eaoaFjb6AgzL/LPLtl1Z4u9zprCgVBLDXaLl8P+4PCY'
    'hHLBaHDLO3xptDI3g/rD4dFmAve60hw6lcQe8DwUrepJATa3WGreRM3GmlzaHjia8y7l'
    'mPi/n8StPoThQwo+l5wL4OuJoj+AKSKuFNdSi0rVajcCAQIEggEEAoIBAEjucSf/Cfbj'
    'eH3DcsQFyPbCj3O1ZjErOPVfafN2sABD6S9/vvM3PDD5C+W+V5/hDPhSom7SoVWxa5Os'
    'ohJWkomtg1Lf44r+SYq1rSYflUXBtzovuP6+8po1BJuwQ2Xlgu73pzVUpbs7eadMSG/U'
    '4PytlhOzbni3Hs9jNFMQKYEk6oTx9MgAwuxRjAY1vJ+xFAlIdKpT0HWmqOeELT3Ud/kR'
    'FaNOvulYLzMBuc3yeAlX5rAgfKRm43kILvgiZrNwh31QEPfwyRH0KsiwNU1lA404BsZY'
    'j3BrXtiwEO9dgxMuhMKz4xzpjL6rJxTAukJ0G2CzLCT9t47H9RgA9tz/0ig='
    '-----END PRIVATE KEY-----';

String wrapPem(String begin, String end, List<int> derBytes) {
  return '$begin\n${base64Encode(derBytes)}\n$end\n';
}

Uint8List derFromPem(DhPrivateKeyCodec codec, String pem) {
  return base64Decode(codec.removeDelimiters(pem));
}

void main() {
  DhPrivateKeyCodec codec = DhPrivateKeyCodec();
  String legacyKey(
    DhParameter group,
    int bits,
    BigInt value, {
    bool public = false,
  }) {
    final params = ASN1Sequence()
      ..add(ASN1Integer(group.p))
      ..add(ASN1Integer(group.g))
      ..add(ASN1Integer(BigInt.from(bits)));
    final algorithm = ASN1Sequence()
      ..add(ASN1ObjectIdentifier(DhKeyCodec.oId))
      ..add(params);
    final bytes = value.toBigEndianBytes();
    final outer = ASN1Sequence();
    if (!public) outer.add(ASN1Integer(BigInt.zero));
    outer.add(algorithm);
    outer.add(public ? ASN1BitString(bytes) : ASN1OctetString(bytes));
    final type = public ? 'PUBLIC' : 'PRIVATE';
    return '-----BEGIN $type KEY-----${base64Encode(outer.encodedBytes)}-----END $type KEY-----';
  }

  group('1.x key migration', () {
    for (final group in const [
      // ignore: deprecated_member_use_from_same_package
      DhGroup.g1, DhGroup.g2, DhGroup.g5, DhGroup.g14,
      // ignore: deprecated_member_use_from_same_package
      DhGroup.g22, DhGroup.g23, DhGroup.g24,
    ]) {
      test('$group preserves the public value and shared secret', () {
        final domain = group.parameter;
        final q = domain.q!;
        final bits = domain.l == null ? q.bitLength : 2048;
        final x = (BigInt.one << bits) - BigInt.one;
        final y = domain.g.modPow(x, domain.p);
        final original = legacyKey(domain, bits, x);
        final public = legacyKey(domain, bits, y, public: true);
        final key = DhPrivateKey.fromLegacyPem(original);
        final peer = DhPublicKey(
          domain.g.modPow(BigInt.two, domain.p),
          parameter: domain,
        );
        final migrated = DhPublicKey.fromLegacyPem(public);
        expect(key.value, x % q);
        expect(key.parameter.l, isNull);
        expect(migrated.value, y);
        expect(() => DhPrivateKey.fromPem(original), throwsFormatException);
        final engine = DhPkcs3Engine.fromKeyPair(
          DhKeyPair(
            privateKey: DhPrivateKey.fromPem(key.toPem()),
            publicKey: DhPublicKey.fromPem(migrated.toPem()),
          ),
        );
        expect(
          engine.computeSharedSecretBytes(peer).toBigInt(),
          peer.value.modPow(x, domain.p),
        );
        if (domain.l == null) {
          expect(migrated.toLegacyPem(), public);
          final valid = q - BigInt.two;
          final unchanged = DhPrivateKey.fromLegacyPem(
            legacyKey(domain, bits, valid),
          );
          expect(unchanged.value, valid);
          expect(unchanged.parameter.l, bits);
        }
      });
    }

    test('rejects degenerate exponents and incorrect lengths', () {
      final domain = DhGroup.g24.parameter;
      final q = domain.q!;
      for (final x in [q, q + BigInt.one, q >> 1, BigInt.two, q << 1]) {
        final pem = legacyKey(domain, q.bitLength, x);
        expect(() => DhPrivateKey.fromLegacyPem(pem), throwsFormatException);
      }
      for (final domain in [
        DhGroup.ffdhe2048.parameter,
        DhGroup.g24.parameter,
      ]) {
        final pem = legacyKey(domain, 2048, BigInt.one << 2047);
        expect(() => DhPrivateKey.fromLegacyPem(pem), throwsFormatException);
      }
    });
  });

  test('Test getters', () {
    expect(DhKeyCodec.oId, [1, 2, 840, 113549, 1, 3, 1]);
    expect(codec.beginDelimiter, '-----BEGIN PRIVATE KEY-----');
    expect(codec.endDelimiter, '-----END PRIVATE KEY-----');
  });

  group('Test decode', () {
    test('standard key success', () {
      DhPrivateKey key = codec.decode(standardPrivateKeyPem);

      expect(key, isA<DhPrivateKey>());
      expect(key.value, greaterThan(BigInt.zero));
      expect(key.value, lessThan(key.parameter.p));
      expect(key.parameter.g, BigInt.two);
      expect(key.parameter.l, isNull);
      expect(key.parameter.p.bitLength, 2048);
    });

    test('legacy raw key payload success', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.from(5),
      );
      ASN1Sequence algorithm = ASN1Sequence()
        ..add(ASN1ObjectIdentifier(DhKeyCodec.oId))
        ..add(DhParameterCodec().asn1Encode(parameter));
      ASN1Sequence outer = ASN1Sequence()
        ..add(ASN1Integer(BigInt.zero))
        ..add(algorithm)
        ..add(ASN1OctetString([7]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(() => DhPrivateKey.fromPem(pem), throwsFormatException);
      expect(
        DhPrivateKey.fromLegacyPem(pem),
        DhPrivateKey(BigInt.from(7), parameter: parameter),
      );
    });

    test('explicit 1.x migration preserves ambiguous raw bytes', () {
      final parameter = DhGroup.ffdhe2048.parameter;
      final key = DhPrivateKey(BigInt.from(9), parameter: parameter);
      // The 1.x unsigned integer 0x020109 is also a complete DER INTEGER 9.
      final pem = key.toPem().replaceAll('\n', '');
      final migrated = DhPrivateKey.fromLegacyPem(pem);
      expect(DhPrivateKey.fromPem(pem).value, BigInt.from(9));
      expect(migrated.value, BigInt.from(0x020109));
      expect(DhPrivateKey.fromPem(migrated.toPem()), migrated);
    });

    test('private PEM errors discard the source, offset and payload', () {
      const marker = 'private-test-marker';
      final error = throwsA(
        isA<FormatException>()
            .having((e) => e.source, 'source', isNull)
            .having((e) => e.offset, 'offset', isNull)
            .having((e) => e.toString(), 'message', isNot(contains(marker))),
      );
      for (final body in ['AAA!$marker', 'A' * (16 * 1024)]) {
        final pem = '${codec.beginDelimiter}$body${codec.endDelimiter}';
        expect(() => DhPrivateKey.fromPem(pem), error);
        expect(() => DhPrivateKey.fromLegacyPem(pem), error);
      }
    });

    test('private key attributes are checked and omitted on export', () {
      final key = DhPrivateKey(
        BigInt.from(7),
        parameter: DhGroup.g24.parameter,
      );
      final attributes = ASN1Set(tag: 0xa0)
        ..add(
          ASN1Sequence()
            ..add(ASN1ObjectIdentifier([1, 2, 3]))
            ..add(ASN1Set()..add(ASN1Integer(BigInt.one))),
        );
      final outer = codec.asn1Encode(key)..add(attributes);
      final pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );
      final decoded = DhPrivateKey.fromPem(pem);
      expect(decoded, key);
      expect(decoded.toPem(), key.toPem());
      final invalid = codec.asn1Encode(key)
        ..add(ASN1Set(tag: 0xa0)..add(ASN1Integer(BigInt.one)));
      expect(
        () => DhPrivateKey.fromPem(
          wrapPem(
            codec.beginDelimiter,
            codec.endDelimiter,
            invalid.encodedBytes,
          ),
        ),
        throwsFormatException,
      );
    });

    test('invalid private key version error', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.from(5),
      );
      ASN1Sequence algorithm = ASN1Sequence()
        ..add(ASN1ObjectIdentifier(DhKeyCodec.oId))
        ..add(DhParameterCodec().asn1Encode(parameter));
      ASN1Sequence outer = ASN1Sequence()
        ..add(ASN1Integer(BigInt.one))
        ..add(algorithm)
        ..add(ASN1OctetString([0x02, 0x01, 0x07]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(() => codec.decode(pem), throwsA(isA<FormatException>()));
    });

    test('error', () {
      String pem = standardPrivateKeyPem.replaceFirst('A', '!');

      expect(() => codec.decode(pem), throwsA(isA<FormatException>()));
    });
  });

  group('Test encode', () {
    test('success', () {
      DhPrivateKey privateKey = DhPrivateKey(
        BigInt.from(7),
        parameter: DhParameter(p: BigInt.from(23), g: BigInt.from(5)),
      );

      String pem = codec.encode(privateKey);
      ASN1Sequence outer =
          ASN1Parser(derFromPem(codec, pem)).nextObject() as ASN1Sequence;
      ASN1OctetString octetString = outer.elements[2] as ASN1OctetString;

      expect(pem, startsWith('${codec.beginDelimiter}\n'));
      expect(pem, endsWith('${codec.endDelimiter}\n'));
      expect(
        ((outer.elements[1] as ASN1Sequence).elements[0]
                as ASN1ObjectIdentifier)
            .identifier,
        DhKeyCodec.oIdString,
      );
      expect(octetString.octets, [0x02, 0x01, 0x07]);
      expect(codec.decode(pem), privateKey);
    });

    test('x942 success for predefined group', () {
      DhPrivateKey privateKey = DhPrivateKey(
        BigInt.from(7),
        parameter: DhGroup.g14.parameter,
      );

      String pem = privateKey.toPem(encoding: DhKeyEncoding.x942);
      ASN1Sequence outer =
          ASN1Parser(derFromPem(codec, pem)).nextObject() as ASN1Sequence;
      ASN1Sequence algorithm = outer.elements[1] as ASN1Sequence;
      ASN1Sequence parameters = algorithm.elements[1] as ASN1Sequence;

      expect(
        (algorithm.elements[0] as ASN1ObjectIdentifier).identifier,
        X942DhKeyEncodingStrategy.oidStringValue,
      );
      expect(parameters.elements.length, 3);
      expect(
        (parameters.elements[0] as ASN1Integer).valueAsBigInteger,
        privateKey.parameter.p,
      );
      expect(
        (parameters.elements[1] as ASN1Integer).valueAsBigInteger,
        privateKey.parameter.g,
      );
      expect(
        (parameters.elements[2] as ASN1Integer).valueAsBigInteger,
        privateKey.parameter.q,
      );
      final expected = DhPrivateKey(
        privateKey.value,
        parameter: privateKey.parameter.copyWith(clearL: true),
      );
      expect(codec.decode(pem), expected);
      expect(DhPrivateKey.fromPem(pem), expected);
      expect(() => DhPrivateKey.fromLegacyPem(pem), throwsFormatException);
    });

    test('x942 success for custom parameter with q', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.from(2),
        q: BigInt.from(11),
      );
      DhPrivateKey privateKey = DhPrivateKey(
        BigInt.from(7),
        parameter: parameter,
      );

      expect(privateKey.supportsEncoding(DhKeyEncoding.pkcs3), isFalse);
      expect(() => privateKey.toPem(), throwsUnsupportedError);
      String pem = privateKey.toPem(encoding: DhKeyEncoding.x942);

      expect(DhPrivateKey.fromPem(pem), privateKey);
    });

    test('x942 rejects custom parameter without q', () {
      DhPrivateKey privateKey = DhPrivateKey(
        BigInt.from(7),
        parameter: DhParameter(p: BigInt.from(23), g: BigInt.from(5)),
      );

      expect(privateKey.supportsEncoding(DhKeyEncoding.pkcs3), isTrue);
      expect(privateKey.supportsEncoding(DhKeyEncoding.x942), isFalse);
      expect(
        () => privateKey.toPem(encoding: DhKeyEncoding.x942),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });
}
