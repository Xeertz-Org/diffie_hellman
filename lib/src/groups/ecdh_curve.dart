import 'dart:math';
import 'dart:typed_data';

/// Elliptic curves available for key agreement.
enum EcdhCurve {
  /// X25519 on Curve25519.
  x25519('X25519', 32),

  /// X448 on Curve448.
  x448('X448', 56),

  /// NIST P-256 (secp256r1, also called prime256v1).
  p256('P-256', 32, publicKeyLength: 65);

  /// The algorithm name for display.
  final String algorithm;

  /// Length of the raw private key in bytes.
  final int privateKeyLength;

  /// Length of the raw public key in bytes, including the P-256 point prefix.
  final int publicKeyLength;

  /// Length of the raw agreement result, before key derivation.
  int get sharedSecretLength => privateKeyLength;

  /// Length of the private key. P-256 public keys have a different size.
  @Deprecated('Use privateKeyLength, publicKeyLength or sharedSecretLength.')
  int get keyLength => privateKeyLength;

  const EcdhCurve(this.algorithm, this.privateKeyLength, {int? publicKeyLength})
    : publicKeyLength = publicKeyLength ?? privateKeyLength;

  /// Creates a private key that the application can store and reopen.
  ///
  /// Only use this for a long-lived identity. For a single exchange prefer
  /// `EcdhSession.generate` or `EcdhEngine.generate`, which keep the key
  /// inside OpenSSL. Keep these bytes in protected storage and out of logs.
  /// Reopen the same pair with `fromPrivateKeyBytes` on either interface.
  ///
  /// P-256 returns a 32-byte big-endian scalar in the range 1 to n − 1.
  /// X25519 and X448 return raw RFC 7748 bytes.
  /// Works on every platform without the native library. Throws
  /// [UnsupportedError] if the platform has no secure random numbers.
  Uint8List generatePrivateKeyBytes() {
    final random = Random.secure();
    final bytes = Uint8List(privateKeyLength);
    do {
      for (var i = 0; i < bytes.length; i++) {
        bytes[i] = random.nextInt(256);
      }
    } while (this == p256 && !_validP256Scalar(bytes));
    return bytes;
  }

  /// Maximum user-supplied label length, in bytes.
  ///
  /// The 1024-byte OpenSSL HKDF context also carries both public keys.
  int get maxInfoLength => 1024 - 2 * publicKeyLength;
}

// Unlike RFC 7748, a named EC group is a parameter, not the algorithm.
extension OpenSslCurve on EcdhCurve {
  String get keyManagement => this == EcdhCurve.p256 ? 'EC' : algorithm;
  String get keyExchange => this == EcdhCurve.p256 ? 'ECDH' : algorithm;
}

// NIST SP 800-186 §3.2.1.3: order of the P-256 base point, big-endian.
const _p256Order = [
  0xff,
  0xff,
  0xff,
  0xff,
  0x00,
  0x00,
  0x00,
  0x00,
  0xff,
  0xff,
  0xff,
  0xff,
  0xff,
  0xff,
  0xff,
  0xff,
  0xbc,
  0xe6,
  0xfa,
  0xad,
  0xa7,
  0x17,
  0x9e,
  0x84,
  0xf3,
  0xb9,
  0xca,
  0xc2,
  0xfc,
  0x63,
  0x25,
  0x51,
];

// Check every byte without creating an immutable copy of the private scalar.
bool _validP256Scalar(Uint8List bytes) {
  var nonzero = 0;
  var borrow = 0;
  for (var i = _p256Order.length - 1; i >= 0; i--) {
    nonzero |= bytes[i];
    borrow = ((bytes[i] - _p256Order[i] - borrow) >> 8) & 1;
  }
  return nonzero != 0 && borrow == 1;
}

/// Prepare an owned, fixed-size secret buffer for OSSL_PARAM_construct_BN.
/// Only mutate the temporary buffer that OpenSSL's caller will erase.
void prepareP256Scalar(Uint8List bytes, Endian order) {
  if (!_validP256Scalar(bytes)) {
    throw ArgumentError('Invalid P-256 private key', 'bytes');
  }
  if (order == Endian.little) {
    for (var i = 0, j = bytes.length - 1; i < j; i++, j--) {
      final byte = bytes[i];
      bytes[i] = bytes[j];
      bytes[j] = byte;
    }
  }
}
