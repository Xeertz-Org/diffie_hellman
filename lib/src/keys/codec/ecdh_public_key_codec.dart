import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';

/// Canonical SubjectPublicKeyInfo: RFC 8410 for X25519 and X448, RFC 5480
/// with a named curve and an uncompressed point for P-256.
abstract final class EcdhPublicKeyCodec {
  static List<int> _header(EcdhCurve curve) => switch (curve) {
    // SEQUENCE { SEQUENCE { OID 1.3.101.110 }, BIT STRING }
    EcdhCurve.x25519 => const [
      0x30,
      0x2a,
      0x30,
      0x05,
      0x06,
      0x03,
      0x2b,
      0x65,
      0x6e,
      0x03,
      0x21,
      0,
    ],
    // SEQUENCE { SEQUENCE { OID 1.3.101.111 }, BIT STRING }
    EcdhCurve.x448 => const [
      0x30,
      0x42,
      0x30,
      0x05,
      0x06,
      0x03,
      0x2b,
      0x65,
      0x6f,
      0x03,
      0x39,
      0,
    ],
    // id-ecPublicKey (1.2.840.10045.2.1), prime256v1 (1.2.840.10045.3.1.7).
    EcdhCurve.p256 => const [
      0x30,
      0x59,
      0x30,
      0x13,
      0x06,
      0x07,
      0x2a,
      0x86,
      0x48,
      0xce,
      0x3d,
      0x02,
      0x01,
      0x06,
      0x08,
      0x2a,
      0x86,
      0x48,
      0xce,
      0x3d,
      0x03,
      0x01,
      0x07,
      0x03,
      0x42,
      0x00,
    ],
  };

  static Uint8List encodeDer(EcdhCurve curve, Uint8List bytes) =>
      Uint8List.fromList([..._header(curve), ...bytes]);

  static (EcdhCurve, Uint8List) decodeDer(Uint8List der) {
    for (final curve in EcdhCurve.values) {
      final header = _header(curve);
      if (der.length != header.length + curve.publicKeyLength) continue;
      for (var i = 0; i < header.length; i++) {
        if (der[i] != header[i]) {
          throw const FormatException('Invalid public key header');
        }
      }
      return (curve, Uint8List.sublistView(der, header.length));
    }
    throw const FormatException('Invalid public key length');
  }
}
