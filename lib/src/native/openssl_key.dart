import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/native/hkdf.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/native/openssl_provider.dart';
import 'package:diffie_hellman/src/native/pkcs8.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:diffie_hellman/src/utils/bytes.dart';
import 'package:ffi/ffi.dart';

typedef _Key = Pointer<ssl.evp_pkey_st>;

/// Sole owner of an EVP_PKEY reference. Shorter-lived objects belong to an
/// arena that is always released before the synchronous call returns.
final class OpenSslKey implements Finalizable {
  static bool supports(EcdhCurve curve) => OpenSslProvider.supports(curve);

  static final _finalizer = NativeFinalizer(ssl.addresses.EVP_PKEY_free.cast());

  final EcdhPublicKey publicKey;
  _Key _handle;

  OpenSslKey._(this._handle, this.publicKey) {
    _finalizer.attach(this, _handle.cast(), detach: this);
  }

  factory OpenSslKey.generate(EcdhCurve curve) {
    OpenSslProvider.require(curve);
    return using((arena) {
      final context = arena.own(
        ssl.EVP_PKEY_CTX_new_from_name(
          nullptr,
          opensslNames.algorithm(curve),
          nullptr,
        ),
        ssl.EVP_PKEY_CTX_free,
      );
      final key = arena<_Key>();
      if (ssl.EVP_PKEY_keygen_init(context) != 1 ||
          ssl.EVP_PKEY_generate(context, key) != 1) {
        ssl.EVP_PKEY_free(key.value);
        failOpenSsl();
      }
      return OpenSslKey._adopt(arena, curve, key.value);
    });
  }

  factory OpenSslKey.fromBytes(EcdhCurve curve, List<int> bytes) {
    OpenSslProvider.require(curve);
    final length = curve.keyLength;
    if (bytes.length != length) {
      throw ArgumentError('Expected $length private key bytes', 'bytes');
    }
    return using((arena) {
      final buffer = arena.secret(length);
      copyBytes(bytes, buffer.cast<Uint8>().asTypedList(length), 'bytes');
      final key = ssl.EVP_PKEY_new_raw_private_key_ex(
        nullptr,
        opensslNames.algorithm(curve),
        nullptr,
        buffer,
        length,
      );
      return OpenSslKey._adopt(arena, curve, key);
    });
  }

  factory OpenSslKey.fromEncryptedPrivateKey(
    EcdhEncryptedPrivateKey backup,
    Uint8List password,
    EcdhPublicKey expectedPublicKey,
  ) {
    OpenSslProvider.require(expectedPublicKey.curve);
    return using((arena) {
      final key = Pkcs8.decrypt(arena, backup, password);
      return OpenSslKey._adopt(
        arena,
        expectedPublicKey.curve,
        key,
        expectedPublicKey: expectedPublicKey,
      );
    });
  }

  factory OpenSslKey._adopt(
    Arena arena,
    EcdhCurve curve,
    _Key key, {
    EcdhPublicKey? expectedPublicKey,
  }) {
    if (key == nullptr) failOpenSsl();
    try {
      if (expectedPublicKey != null &&
          ssl.EVP_PKEY_is_a(key, opensslNames.algorithm(curve)) != 1) {
        Pkcs8.invalidKey();
      }
      final length = curve.keyLength;
      final written = arena<Size>()..value = length;
      final buffer = arena<Uint8>(length);
      if (ssl.EVP_PKEY_get_raw_public_key(key, buffer.cast(), written) != 1 ||
          written.value != length) {
        failOpenSsl();
      }
      final public = EcdhPublicKey.fromBytes(
        buffer.asTypedList(length),
        curve: curve,
      );
      if (expectedPublicKey != null && public != expectedPublicKey) {
        Pkcs8.invalidKey();
      }
      return OpenSslKey._(key, public);
    } catch (_) {
      ssl.EVP_PKEY_free(key);
      rethrow;
    }
  }

  bool get isDisposed => _handle == nullptr;

  EcdhEncryptedPrivateKey exportEncryptedPrivateKey(Uint8List password) {
    if (isDisposed) throw StateError('The private key has been disposed');
    return Pkcs8.encrypt(_handle, password);
  }

  void dispose() {
    if (isDisposed) return;
    _finalizer.detach(this);
    ssl.EVP_PKEY_free(_handle);
    _handle = nullptr;
  }

  DerivedKeys derive(
    EcdhPublicKey peer, {
    required Uint8List salt,
    required Uint8List info,
    Uint8List? secondInfo,
    required int length,
  }) => using((arena) {
    final shared = _agree(arena, peer);
    final hkdf = HkdfSha256(arena, publicKey, peer);
    return hkdf.derive(
      shared,
      salt: salt,
      info: info,
      secondInfo: secondInfo,
      length: length,
    );
  });

  Pointer<UnsignedChar> _agree(Arena arena, EcdhPublicKey peer) {
    // Reading a caller-supplied List can re-enter dispose. Check again here,
    // after all inputs have been copied and before handing the key to OpenSSL.
    if (isDisposed) throw StateError('The private key has been disposed');
    final context = arena.own(
      ssl.EVP_PKEY_CTX_new_from_pkey(nullptr, _handle, nullptr),
      ssl.EVP_PKEY_CTX_free,
    );
    if (ssl.EVP_PKEY_derive_init(context) != 1) failOpenSsl();

    final length = peer.curve.keyLength;
    final other = arena.own(
      ssl.EVP_PKEY_new_raw_public_key_ex(
        nullptr,
        opensslNames.algorithm(peer.curve),
        nullptr,
        arena.bytes(peer.bytes),
        length,
      ),
      ssl.EVP_PKEY_free,
    );
    final written = arena<Size>()..value = length;
    final shared = arena.secret(length);
    final zeros = arena<Uint8>(length);
    if (ssl.EVP_PKEY_derive_set_peer(context, other) != 1 ||
        ssl.EVP_PKEY_derive(context, shared, written) != 1 ||
        written.value != length ||
        ssl.CRYPTO_memcmp(shared.cast(), zeros.cast(), length) == 0) {
      ssl.ERR_clear_error();
      throw ArgumentError('Invalid peer public key', 'otherPublicKey');
    }
    return shared;
  }
}
