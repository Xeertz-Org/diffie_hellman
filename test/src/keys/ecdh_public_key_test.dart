import 'dart:convert';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  for (final curve in EcdhCurve.values) {
    final input = Uint8List.fromList(List.generate(curve.keyLength, (i) => i));
    final public = EcdhPublicKey.fromBytes(input, curve: curve);

    group(curve.algorithm, () {
      test('keeps an immutable copy and compares by curve and bytes', () {
        final bytes = Uint8List.fromList(input);
        final copy = EcdhPublicKey.fromBytes(bytes, curve: curve);
        bytes.first ^= 1;
        expect(copy, public);
        expect(copy.hashCode, public.hashCode);
        expect(copy, isNot(EcdhPublicKey.fromBytes(bytes, curve: curve)));
        expect(() => copy.bytes[0] = 0, throwsUnsupportedError);
        expect(
          () => copy.bytes.buffer.asUint8List()[0] = 0,
          throwsUnsupportedError,
        );
        expect(copy.bytes, input);
        expect(copy.toString(), 'EcdhPublicKey(${curve.algorithm})');
      });

      test('rejects invalid raw encodings before copying to a byte array', () {
        for (final bytes in [
          Uint8List(curve.keyLength - 1),
          Uint8List(curve.keyLength + 1),
          public.bytes.toList()..first = -1,
          public.bytes.toList()..last = 256,
        ]) {
          expect(
            () => EcdhPublicKey.fromBytes(bytes, curve: curve),
            throwsArgumentError,
          );
        }
      });

      test('reads one public key from DER or a PEM block with CRLF', () {
        final der = public.toDer();
        final imported = EcdhPublicKey.fromDer(der);
        der.last ^= 1;
        expect(imported, public);
        final pem = public.toPem().replaceAll('\n', '\r\n');
        expect(EcdhPublicKey.fromPem(' \n$pem '), public);
      });

      test('requires an exact RFC 8410 header, length and bit count', () {
        final der = public.toDer();
        for (final malformed in [
          der.sublist(1),
          Uint8List.fromList([...der, 0]),
          Uint8List.fromList(der)..[8] = 0x70, // Ed25519
          Uint8List.fromList(der)..[11] = 1, // Unused bits
          Uint8List.fromList(der)..[1] = 0x80, // Indefinite length
        ]) {
          expect(() => EcdhPublicKey.fromDer(malformed), throwsFormatException);
        }
      });
    });
  }

  test('rejects malformed, ambiguous or oversized PEM without echoing it', () {
    final key = EcdhPublicKey.fromBytes(
      Uint8List(EcdhCurve.x25519.keyLength),
      curve: EcdhCurve.x25519,
    );
    final pem = key.toPem();
    const sensitive = '@private-input@';
    for (final text in [
      '$pem$pem',
      'trailing\n$pem',
      '${pem}junk',
      pem.replaceAll('PUBLIC', 'PRIVATE'),
      pem.replaceFirst(base64Encode(key.toDer()), sensitive),
      pem.replaceFirst('=', ''),
      for (var n = 5; n <= 10; n++)
        '-----BEGIN PUBLIC KEY${'-' * n}END PUBLIC KEY-----',
      '${' ' * (16 * 1024)}$pem',
    ]) {
      expect(
        () => EcdhPublicKey.fromPem(text),
        throwsA(
          isA<FormatException>()
              .having((e) => e.source, 'source', isNull)
              .having((e) => e.offset, 'offset', isNull)
              .having(
                (e) => e.toString(),
                'description',
                isNot(anyOf(contains(text.trim()), contains(sensitive))),
              ),
        ),
      );
    }
  });
}
