import 'dart:convert';
import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:diffie_hellman/diffie_hellman.dart' show DhGroup, DhKeyEncoding;
import 'package:diffie_hellman/src/keys/codec/dh_key_encoding_strategy.dart';
import 'package:diffie_hellman/src/keys/codec/dh_key_codec.dart';
import 'package:diffie_hellman/src/keys/codec/dh_public_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:diffie_hellman/src/spec/codec/dh_parameter_codec.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:test/test.dart';

const String standardPublicKeyPem =
    '-----BEGIN PUBLIC KEY-----'
    'MIICJDCCARcGCSqGSIb3DQEDATCCAQgCggEBAIcjxlcFdybmHMukoDlQbpv7gnXQ58Lf'
    'KITR+nZQbuRXeJCXHDm1sB40IrvRNzU1fGwlCjHpmdcV6NUEiD2T39xVFxX8p8+I80EK'
    'xopImraK2+Q9AKJKFOwyF7akwhggdRLg9lQ3oVLEhJdRRjRvX88gT77kiYOWnjVdWSs7'
    '/94dJrWDLxRKSbdt3C2T7eaoaFjb6AgzL/LPLtl1Z4u9zprCgVBLDXaLl8P+4PCYhHLB'
    'aHDLO3xptDI3g/rD4dFmAve60hw6lcQe8DwUrepJATa3WGreRM3GmlzaHjia8y7lmPi/'
    'n8StPoThQwo+l5wL4OuJoj+AKSKuFNdSi0rVajcCAQIDggEFAAKCAQB+ZF2EgwIZWZkd'
    'RDzrIv3lRlBg/v1AYaYytjDzeL6G3NxvcB9uXBtsHJu9E9K0TRs2B0zYCX1v9yhAwM9r'
    'YGOqnjflqAVMhodtjLURCvamslEbnoCg3Gm8uYPu6KkTvDpjPGedKOjQNWAgJQREi1Wv'
    '+ZgTSR4TnzIFmPsxaWgifIV9Eo+mnHtMk9BynX5c4eh3FUwSAcilT4UbMHHDzNwYDda3'
    'gu3CQKDun+nF3nFYWg1iRZHr/6pjOgngIMPX4YSzpezbk3EXGe2qYKDBOxWoepIHnWt3'
    'e+8gWxPdyXB6oB3P/7+xrIXw4myJ0I2o8j78sq4hKXA0LQq1y2m8yrJ9'
    '-----END PUBLIC KEY-----';

String wrapPem(String begin, String end, List<int> derBytes) {
  return '$begin\n${base64Encode(derBytes)}\n$end\n';
}

Uint8List derFromPem(DhPublicKeyCodec codec, String pem) {
  return base64Decode(codec.removeDelimiters(pem));
}

void main() {
  DhPublicKeyCodec codec = DhPublicKeyCodec();
  test('Test getters', () {
    expect(codec.beginDelimiter, '-----BEGIN PUBLIC KEY-----');
    expect(codec.endDelimiter, '-----END PUBLIC KEY-----');
  });

  group('Test decode', () {
    test('standard key success', () {
      DhPublicKey key = codec.decode(standardPublicKeyPem);

      expect(key, isA<DhPublicKey>());
      expect(key.value, greaterThan(BigInt.one));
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
        ..add(algorithm)
        ..add(ASN1BitString([8]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(() => DhPublicKey.fromPem(pem), throwsFormatException);
      expect(
        DhPublicKey.fromLegacyPem(pem),
        DhPublicKey(BigInt.from(8), parameter: parameter),
      );
      final key = DhPublicKey(BigInt.from(8), parameter: parameter);
      expect(key.toLegacyPem(), pem.replaceAll('\n', ''));
      expect(key.toPem(), isNot(key.toLegacyPem()));
    });

    test(
      'key payload requires one positive, minimal, byte-aligned DER integer',
      () {
        final domain = DhGroup.ffdhe2048.parameter;
        final algorithm = ASN1Sequence()
          ..add(ASN1ObjectIdentifier(DhKeyCodec.oId))
          ..add(DhParameterCodec().asn1Encode(domain));
        for (final bits in [
          ASN1BitString([2, 1, 8], unusedbits: 1),
          ASN1BitString([10, 1, 8]),
          ASN1BitString([2, 0]),
          ASN1BitString([2, 1, 0]),
          ASN1BitString([2, 1, 255]),
          ASN1BitString([2, 2, 0, 8]),
          ASN1BitString([2, 0x81, 1, 8]),
          ASN1BitString([2, 1, 8, 0]),
          ASN1BitString([2, 2, 8]),
        ]) {
          final outer = ASN1Sequence()
            ..add(algorithm)
            ..add(bits);
          final pem = wrapPem(
            codec.beginDelimiter,
            codec.endDelimiter,
            outer.encodedBytes,
          );
          expect(() => DhPublicKey.fromPem(pem), throwsFormatException);
        }
        final key = DhPublicKey(BigInt.from(128), parameter: domain);
        expect(DhPublicKey.fromPem(key.toPem()), key);
        final pem = DhPublicKey(BigInt.from(8), parameter: domain).toPem();
        expect(DhPublicKey.fromLegacyPem(pem).value, BigInt.from(0x020108));
      },
    );

    test('x942 with subgroup factor j success', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.two,
        q: BigInt.from(11),
      );
      ASN1Sequence domainParameters = ASN1Sequence()
        ..add(ASN1Integer(parameter.p))
        ..add(ASN1Integer(parameter.g))
        ..add(ASN1Integer(parameter.q!))
        ..add(ASN1Integer(BigInt.two));
      ASN1Sequence algorithm = ASN1Sequence()
        ..add(
          ASN1ObjectIdentifier(const X942DhKeyEncodingStrategy().oidComponents),
        )
        ..add(domainParameters);
      ASN1Sequence outer = ASN1Sequence()
        ..add(algorithm)
        ..add(ASN1BitString([0x02, 0x01, 0x08]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(
        codec.decode(pem),
        DhPublicKey(BigInt.from(8), parameter: parameter),
      );
    });

    test('x942 missing q error', () {
      ASN1Sequence domainParameters = ASN1Sequence()
        ..add(ASN1Integer(BigInt.from(23)))
        ..add(ASN1Integer(BigInt.two));
      ASN1Sequence algorithm = ASN1Sequence()
        ..add(
          ASN1ObjectIdentifier(const X942DhKeyEncodingStrategy().oidComponents),
        )
        ..add(domainParameters);
      ASN1Sequence outer = ASN1Sequence()
        ..add(algorithm)
        ..add(ASN1BitString([0x02, 0x01, 0x08]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(() => codec.decode(pem), throwsA(isA<FormatException>()));
    });

    test('X9.42 validation metadata may follow q or the cofactor', () {
      final seed = ASN1BitString([0x80], unusedbits: 7);
      final validation = ASN1Sequence()
        ..add(seed)
        ..add(ASN1Integer(BigInt.zero));
      final invalid = ASN1Sequence()
        ..add(seed)
        ..add(ASN1Integer(-BigInt.one));
      for (final (extra, valid) in <(List<ASN1Object>, bool)>[
        ([validation], true),
        ([ASN1Integer(BigInt.two), validation], true),
        ([ASN1Integer(BigInt.from(3))], false),
        ([invalid], false),
        ([validation, ASN1Integer(BigInt.two)], false),
      ]) {
        final domain = ASN1Sequence()
          ..add(ASN1Integer(BigInt.from(23)))
          ..add(ASN1Integer(BigInt.two))
          ..add(ASN1Integer(BigInt.from(11)));
        for (final field in extra) {
          domain.add(field);
        }
        final algorithm = ASN1Sequence()
          ..add(
            ASN1ObjectIdentifier(
              const X942DhKeyEncodingStrategy().oidComponents,
            ),
          )
          ..add(domain);
        final outer = ASN1Sequence()
          ..add(algorithm)
          ..add(ASN1BitString([2, 1, 8]));
        final pem = wrapPem(
          codec.beginDelimiter,
          codec.endDelimiter,
          outer.encodedBytes,
        );
        if (valid) {
          expect(DhPublicKey.fromPem(pem).parameter.q, BigInt.from(11));
        } else {
          expect(() => DhPublicKey.fromPem(pem), throwsFormatException);
        }
      }
    });

    test('unknown OID error', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.from(5),
      );
      ASN1Sequence algorithm = ASN1Sequence()
        ..add(ASN1ObjectIdentifier([1, 2, 3]))
        ..add(DhParameterCodec().asn1Encode(parameter));
      ASN1Sequence outer = ASN1Sequence()
        ..add(algorithm)
        ..add(ASN1BitString([0x02, 0x01, 0x08]));
      String pem = wrapPem(
        codec.beginDelimiter,
        codec.endDelimiter,
        outer.encodedBytes,
      );

      expect(() => codec.decode(pem), throwsA(isA<FormatException>()));
    });

    test('error', () {
      String pem = standardPublicKeyPem.replaceFirst('A', '!');

      expect(() => codec.decode(pem), throwsA(isA<FormatException>()));
    });
  });

  group('Test encode', () {
    test('DER preserves sign and length boundaries for key values', () {
      final domain = DhGroup.ffdhe8192.parameter;
      for (final bits in [
        7,
        8,
        9,
        15,
        16,
        31,
        32,
        33,
        1015,
        1016,
        2040,
        8192,
      ]) {
        final value = BigInt.one << (bits - 1);
        final key = DhPublicKey(value, parameter: domain);
        final der = derFromPem(codec, key.toPem());
        final outer = ASN1Parser(der).nextObject() as ASN1Sequence;
        final field = outer.elements[1] as ASN1BitString;
        expect(
          field.stringValue,
          ASN1Integer(value).encodedBytes,
          reason: '$bits bits',
        );
      }
    });

    test('success', () {
      DhPublicKey publicKey = DhPublicKey(
        BigInt.from(8),
        parameter: DhParameter(p: BigInt.from(23), g: BigInt.from(5)),
      );

      String pem = codec.encode(publicKey);
      ASN1Sequence outer =
          ASN1Parser(derFromPem(codec, pem)).nextObject() as ASN1Sequence;
      ASN1BitString bitString = outer.elements[1] as ASN1BitString;

      expect(pem, startsWith('${codec.beginDelimiter}\n'));
      expect(pem, endsWith('${codec.endDelimiter}\n'));
      expect(
        ((outer.elements[0] as ASN1Sequence).elements[0]
                as ASN1ObjectIdentifier)
            .identifier,
        DhKeyCodec.oIdString,
      );
      expect(bitString.stringValue, [0x02, 0x01, 0x08]);
      expect(codec.decode(pem), publicKey);
    });

    test('x942 success for predefined group', () {
      DhPublicKey publicKey = DhPublicKey(
        BigInt.from(8),
        parameter: DhGroup.g14.parameter,
      );

      String pem = publicKey.toPem(encoding: DhKeyEncoding.x942);
      ASN1Sequence outer =
          ASN1Parser(derFromPem(codec, pem)).nextObject() as ASN1Sequence;
      ASN1Sequence algorithm = outer.elements[0] as ASN1Sequence;
      ASN1Sequence parameters = algorithm.elements[1] as ASN1Sequence;

      expect(
        (algorithm.elements[0] as ASN1ObjectIdentifier).identifier,
        X942DhKeyEncodingStrategy.oidStringValue,
      );
      expect(parameters.elements.length, 3);
      expect(
        (parameters.elements[0] as ASN1Integer).valueAsBigInteger,
        publicKey.parameter.p,
      );
      expect(
        (parameters.elements[1] as ASN1Integer).valueAsBigInteger,
        publicKey.parameter.g,
      );
      expect(
        (parameters.elements[2] as ASN1Integer).valueAsBigInteger,
        publicKey.parameter.q,
      );
      final expected = DhPublicKey(
        publicKey.value,
        parameter: publicKey.parameter.copyWith(clearL: true),
      );
      expect(codec.decode(pem), expected);
      expect(DhPublicKey.fromPem(pem), expected);
      expect(() => DhPublicKey.fromLegacyPem(pem), throwsFormatException);
    });

    test('x942 success for custom parameter with q', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.from(2),
        q: BigInt.from(11),
      );
      DhPublicKey publicKey = DhPublicKey(BigInt.from(8), parameter: parameter);

      expect(publicKey.supportsEncoding(DhKeyEncoding.pkcs3), isFalse);
      expect(() => publicKey.toPem(), throwsUnsupportedError);
      expect(() => publicKey.toLegacyPem(), throwsUnsupportedError);
      String pem = publicKey.toPem(encoding: DhKeyEncoding.x942);

      expect(DhPublicKey.fromPem(pem), publicKey);
    });

    test('x942 rejects custom parameter without q', () {
      DhPublicKey publicKey = DhPublicKey(
        BigInt.from(8),
        parameter: DhParameter(p: BigInt.from(23), g: BigInt.from(5)),
      );

      expect(publicKey.supportsEncoding(DhKeyEncoding.pkcs3), isTrue);
      expect(publicKey.supportsEncoding(DhKeyEncoding.x942), isFalse);
      expect(
        () => publicKey.toPem(encoding: DhKeyEncoding.x942),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });
}
