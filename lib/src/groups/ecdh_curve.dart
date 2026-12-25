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

  /// Maximum user-supplied label length, in bytes.
  ///
  /// The 1024-byte OpenSSL HKDF context also carries both public keys.
  int get maxInfoLength => 1024 - 2 * keyLength;
}
