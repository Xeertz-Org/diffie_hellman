import 'dart:typed_data';

/// Validate the RFC 8018 envelope before OpenSSL runs a password-based KDF.
/// Accept only the bounded profile used for our two RFC 8410 key types.
abstract final class EcdhEncryptedPrivateKeyCodec {
  static const saltLength = 16;
  static const iterations = 600000;
  static const _maxIterations = 1000000;
  static const _maxPasswordLength = 1024;

  static void checkPassword(Uint8List password) {
    if (password.isEmpty || password.length > _maxPasswordLength) {
      throw ArgumentError('Expected 1..$_maxPasswordLength bytes', 'password');
    }
  }

  // RFC 8018 appendix A. PBES2 and PBKDF2 share the PKCS #5 OID prefix.
  static const _pkcs5 = [
    0x06,
    0x09,
    0x2a,
    0x86,
    0x48,
    0x86,
    0xf7,
    0x0d,
    0x01,
    0x05,
  ];
  static const _pbes2 = [..._pkcs5, 0x0d];
  static const _pbkdf2 = [..._pkcs5, 0x0c];
  static const _hmacSha256 = [
    0x30,
    0x0c,
    0x06,
    0x08,
    0x2a,
    0x86,
    0x48,
    0x86,
    0xf7,
    0x0d,
    0x02,
    0x09,
    0x05,
    0x00,
  ];
  static const _aes256Cbc = [
    0x30,
    0x1d,
    0x06,
    0x09,
    0x60,
    0x86,
    0x48,
    0x01,
    0x65,
    0x03,
    0x04,
    0x01,
    0x2a,
    0x04,
    0x10,
  ];

  static Uint8List decodeDer(Uint8List input) {
    // Only the outer sequence needs a long-form length, with one octet.
    if (input.length > 3 + 0xff) _invalid();
    final der = Uint8List.fromList(input);
    var offset = 0;
    int byte() {
      if (offset >= der.length) _invalid();
      return der[offset++];
    }

    void expect(List<int> bytes) {
      for (final expected in bytes) {
        if (byte() != expected) _invalid();
      }
    }

    int sequenceEnd() {
      if (byte() != 0x30) _invalid();
      final length = byte();
      if (length >= 128) _invalid();
      return offset + length;
    }

    expect([0x30, 0x81, der.length - 3]);
    final algorithmEnd = sequenceEnd();
    expect(_pbes2);
    if (sequenceEnd() != algorithmEnd) _invalid();
    final kdfEnd = sequenceEnd();
    expect(_pbkdf2);
    if (sequenceEnd() != kdfEnd || byte() != 0x04) _invalid();
    final salt = byte();
    // OpenSSL 3.0 and 3.1 use eight salt bytes. New exports always use 16.
    if (salt != 8 && salt != saltLength) _invalid();
    offset += salt;
    expect(const [0x02, 0x03]);
    final rounds = (byte() << 16) | (byte() << 8) | byte();
    if (rounds < iterations || rounds > _maxIterations) _invalid();
    // RFC 8018 appendix A.2 allows an explicit keyLength in octets.
    if (offset < der.length && der[offset] == 0x02) {
      expect(const [0x02, 0x01, 32]); // AES-256.
    }
    expect(_hmacSha256);
    if (offset != kdfEnd) _invalid();
    expect(_aes256Cbc);
    offset += 16; // Initialization vector.
    if (offset != algorithmEnd || byte() != 0x04) _invalid();
    final length = byte();
    // PKCS#8 private keys of 48 or 72 bytes, padded to the next AES block.
    if ((length != 64 && length != 80) || offset + length != der.length) {
      _invalid();
    }
    return der;
  }

  static Never _invalid() =>
      throw const FormatException('Unsupported encrypted PKCS#8 key');
}
