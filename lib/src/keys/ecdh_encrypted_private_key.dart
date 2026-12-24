import 'dart:typed_data';

import 'package:diffie_hellman/src/base/pem_block.dart';
import 'package:diffie_hellman/src/keys/codec/ecdh_encrypted_private_key_codec.dart';

/// An immutable encrypted PKCS#8 private key for storage or transport.
///
/// Only the encryption parameters and envelope are checked here. Restore
/// the key with `EcdhEngine.fromEncryptedPrivateKey` to verify its identity.
/// Protect the integrity of the stored bytes. Keep the password separately.
final class EcdhEncryptedPrivateKey {
  static const _pem = PemBlock('ENCRYPTED PRIVATE KEY');
  final Uint8List _der;

  /// Reads one DER EncryptedPrivateKeyInfo using the OpenSSL PBES2 profile
  /// with PBKDF2-HMAC-SHA256, 600,000 to 1,000,000 iterations, an 8- or
  /// 16-byte salt and AES-256-CBC. An explicit PBKDF2 key length must be
  /// 32 bytes. Throws [FormatException] for unsupported or malformed input.
  EcdhEncryptedPrivateKey.fromDer(Uint8List der)
    : _der = EcdhEncryptedPrivateKeyCodec.decodeDer(der);

  /// Reads one `ENCRYPTED PRIVATE KEY` block. The limits of
  /// [EcdhEncryptedPrivateKey.fromDer] apply.
  factory EcdhEncryptedPrivateKey.fromPem(String pem) =>
      EcdhEncryptedPrivateKey.fromDer(_pem.decode(pem));

  /// Returns a copy of the encrypted DER bytes.
  Uint8List toDer() => Uint8List.fromList(_der);

  /// Writes one `ENCRYPTED PRIVATE KEY` block.
  String toPem() => _pem.encode(_der);

  @override
  String toString() => 'EcdhEncryptedPrivateKey';
}
