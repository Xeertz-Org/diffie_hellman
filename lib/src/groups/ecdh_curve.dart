import 'dart:math';
import 'dart:typed_data';

/// The key agreement functions defined by RFC 7748.
enum EcdhCurve {
  /// X25519 on Curve25519.
  x25519('X25519', 32),

  /// X448 on Curve448.
  x448('X448', 56);

  /// The OpenSSL algorithm name.
  final String algorithm;

  /// Number of bytes in a raw public or private key.
  final int keyLength;

  const EcdhCurve(this.algorithm, this.keyLength);

  /// Creates a private key that the application can store and reopen.
  ///
  /// Only use this for a long-lived identity. For a single exchange prefer
  /// `EcdhSession.generate` or `EcdhEngine.generate`, which keep the key
  /// inside OpenSSL. Keep these bytes in protected storage and out of logs.
  /// Reopen the same pair with `fromPrivateKeyBytes` on either interface.
  ///
  /// Works on every platform without the native library. Throws
  /// [UnsupportedError] if the platform has no secure random numbers.
  Uint8List generatePrivateKeyBytes() {
    final random = Random.secure();
    final bytes = Uint8List(keyLength);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }

  /// Maximum user-supplied label length, in bytes.
  ///
  /// The 1024-byte OpenSSL HKDF context also carries both public keys.
  int get maxInfoLength => 1024 - 2 * keyLength;
}
