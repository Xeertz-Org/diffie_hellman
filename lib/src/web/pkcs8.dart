import 'dart:typed_data';

import 'package:diffie_hellman/src/keys/codec/ecdh_encrypted_private_key_codec.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/web/openssl.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';

/// OpenSSL owns the plaintext and supplies the salt and initialization vector.
abstract final class Pkcs8 {
  static EcdhEncryptedPrivateKey encrypt(
    WasmArena arena,
    int key,
    Uint8List password,
  ) {
    EcdhEncryptedPrivateKeyCodec.checkPassword(password);
    final ssl = arena.ssl;
    final cipher = ssl.aes256Cbc();
    if (cipher == 0) arena.fail();
    final plain = arena.own(
      ssl.encodePrivate(key),
      (ssl, pointer) => ssl.freePlain(pointer),
    );
    final encrypted = arena.own(
      ssl.encrypt(
        ssl.hmacSha256(),
        cipher,
        arena.bytes(password),
        password.length,
        0,
        EcdhEncryptedPrivateKeyCodec.saltLength,
        EcdhEncryptedPrivateKeyCodec.iterations,
        plain,
      ),
      (ssl, pointer) => ssl.freeEncrypted(pointer),
    );
    final length = ssl.encodeEncrypted(encrypted, 0);
    if (length <= 0) arena.fail();
    final start = arena.allocate(length);
    final cursor = arena.word(start);
    if (ssl.encodeEncrypted(encrypted, cursor) != length ||
        arena.read(cursor) != start + length) {
      arena.fail();
    }
    return EcdhEncryptedPrivateKey.fromDer(arena.view(start, length));
  }

  /// The caller adopts the returned key. All other allocations use [arena].
  static int decrypt(
    WasmArena arena,
    EcdhEncryptedPrivateKey backup,
    Uint8List password,
  ) {
    EcdhEncryptedPrivateKeyCodec.checkPassword(password);
    final ssl = arena.ssl;
    final der = backup.toDer();
    final start = arena.bytes(der);
    final cursor = arena.word(start);
    final encrypted = ssl.decodeEncrypted(0, cursor, der.length);
    if (encrypted == 0) invalidKey(ssl);
    arena.own(encrypted, (ssl, pointer) => ssl.freeEncrypted(pointer));
    if (arena.read(cursor) != start + der.length) invalidKey(ssl);
    final plain = ssl.decrypt(
      encrypted,
      arena.bytes(password),
      password.length,
    );
    if (plain == 0) invalidKey(ssl);
    arena.own(plain, (ssl, pointer) => ssl.freePlain(pointer));
    final key = ssl.decodePrivate(plain);
    if (key == 0) invalidKey(ssl);
    return key;
  }

  static Never invalidKey(OpenSsl ssl) {
    ssl.clearError();
    throw const FormatException('Could not restore the encrypted private key');
  }
}
