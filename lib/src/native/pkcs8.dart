import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/keys/codec/ecdh_encrypted_private_key_codec.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:ffi/ffi.dart';

/// OpenSSL owns the plaintext PKCS#8 structure for the duration of one call.
abstract final class Pkcs8 {
  static const _maxPasswordLength = 1024;

  static Pointer<Char> _password(Arena arena, Uint8List password) {
    final length = password.length;
    if (length == 0 || length > _maxPasswordLength) {
      throw ArgumentError('Expected 1..$_maxPasswordLength bytes', 'password');
    }
    final copy = arena.secret(length);
    copy.cast<Uint8>().asTypedList(length).setAll(0, password);
    return copy.cast();
  }

  static EcdhEncryptedPrivateKey encrypt(
    Pointer<ssl.evp_pkey_st> key,
    Uint8List password,
  ) => using((arena) {
    final pass = _password(arena, password);
    final plain = arena.own(
      ssl.EVP_PKEY2PKCS8(key),
      ssl.PKCS8_PRIV_KEY_INFO_free,
    );
    // OpenSSL generates a fresh salt and initialization vector on each call.
    final encrypted = arena.own(
      ssl.PKCS8_encrypt(
        ssl.NID_hmacWithSHA256,
        ssl.EVP_aes_256_cbc(),
        pass,
        password.length,
        nullptr,
        EcdhEncryptedPrivateKeyCodec.saltLength,
        EcdhEncryptedPrivateKeyCodec.iterations,
        plain,
      ),
      ssl.X509_SIG_free,
    );
    final length = ssl.i2d_X509_SIG(encrypted, nullptr);
    if (length <= 0) failOpenSsl();
    final start = arena<Uint8>(length);
    final cursor = arena<Pointer<UnsignedChar>>()..value = start.cast();
    if (ssl.i2d_X509_SIG(encrypted, cursor) != length) failOpenSsl();
    return EcdhEncryptedPrivateKey.fromDer(start.asTypedList(length));
  });

  /// The caller adopts the returned key. All other allocations use [arena].
  static Pointer<ssl.evp_pkey_st> decrypt(
    Arena arena,
    EcdhEncryptedPrivateKey backup,
    Uint8List password,
  ) {
    final pass = _password(arena, password);
    final der = backup.toDer();
    final start = arena.bytes(der);
    final cursor = arena<Pointer<UnsignedChar>>()..value = start;
    final encrypted = ssl.d2i_X509_SIG(nullptr, cursor, der.length);
    if (encrypted == nullptr) invalidKey();
    arena.own(encrypted, ssl.X509_SIG_free);
    if (cursor.value != start + der.length) invalidKey();
    final plain = ssl.PKCS8_decrypt(encrypted, pass, password.length);
    if (plain == nullptr) invalidKey();
    arena.own(plain, ssl.PKCS8_PRIV_KEY_INFO_free);
    final key = ssl.EVP_PKCS82PKEY(plain);
    if (key == nullptr) invalidKey();
    return key;
  }

  static Never invalidKey() {
    ssl.ERR_clear_error();
    throw const FormatException('Could not restore the encrypted private key');
  }
}
