import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/native/hkdf.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/native/openssl_provider.dart';
import 'package:diffie_hellman/src/native/p256.dart';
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
          (curve == EcdhCurve.p256 &&
              ssl.EVP_PKEY_CTX_set_params(context, p256Parameters(arena)) !=
                  1) ||
          ssl.EVP_PKEY_generate(context, key) != 1) {
        ssl.EVP_PKEY_free(key.value);
        failOpenSsl();
      }
      return OpenSslKey._adopt(arena, curve, key.value);
    });
  }

  factory OpenSslKey.fromBytes(EcdhCurve curve, List<int> bytes) {
    OpenSslProvider.require(curve);
    final length = curve.privateKeyLength;
    if (bytes.length != length) {
      throw ArgumentError('Expected $length private key bytes', 'bytes');
    }
    return using((arena) {
      final buffer = arena.secret(length);
      copyBytes(bytes, buffer.cast<Uint8>().asTypedList(length), 'bytes');
      final key = curve == EcdhCurve.p256
          ? importP256(arena, buffer, private: true)
          : ssl.EVP_PKEY_new_raw_private_key_ex(
              nullptr,
              opensslNames.algorithm(curve),
              nullptr,
              buffer,
              length,
            );
      return OpenSslKey._adopt(arena, curve, key);
    });
  }

  factory OpenSslKey._adopt(Arena arena, EcdhCurve curve, _Key key) {
    if (key == nullptr) failOpenSsl();
    try {
      final length = curve.publicKeyLength;
      final written = arena<Size>()..value = length;
      final buffer = arena<Uint8>(length);
      final result = curve == EcdhCurve.p256
          ? ssl.EVP_PKEY_get_octet_string_param(
              key,
              opensslNames.publicKey,
              buffer.cast(),
              length,
              written,
            )
          : ssl.EVP_PKEY_get_raw_public_key(key, buffer.cast(), written);
      if (result != 1 || written.value != length) {
        failOpenSsl();
      }
      final public = EcdhPublicKey.fromBytes(
        buffer.asTypedList(length),
        curve: curve,
      );
      return OpenSslKey._(key, public);
    } catch (_) {
      ssl.EVP_PKEY_free(key);
      rethrow;
    }
  }

  bool get isDisposed => _handle == nullptr;

  void dispose() {
    if (isDisposed) return;
    _finalizer.detach(this);
    ssl.EVP_PKEY_free(_handle);
    _handle = nullptr;
  }

  Uint8List deriveSharedSecret(EcdhPublicKey peer) => using((arena) {
    final shared = _agree(arena, peer);
    return Uint8List.fromList(
      shared.cast<Uint8>().asTypedList(peer.curve.sharedSecretLength),
    );
  });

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
      sharedLength: peer.curve.sharedSecretLength,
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

    final length = peer.curve.sharedSecretLength;
    final buffer = arena.bytes(peer.bytes);
    final other = arena.own(
      peer.curve == EcdhCurve.p256
          ? importP256(arena, buffer, private: false)
          : ssl.EVP_PKEY_new_raw_public_key_ex(
              nullptr,
              opensslNames.algorithm(peer.curve),
              nullptr,
              buffer,
              peer.bytes.length,
            ),
      ssl.EVP_PKEY_free,
    );
    final written = arena<Size>()..value = length;
    final shared = arena.secret(length);
    if (ssl.EVP_PKEY_derive_set_peer(context, other) != 1 ||
        ssl.EVP_PKEY_derive(context, shared, written) != 1 ||
        written.value != length ||
        // RFC 7748's all-zero check does not apply to a P-256 x-coordinate.
        (peer.curve != EcdhCurve.p256 && _isZero(arena, shared, length))) {
      ssl.ERR_clear_error();
      throw ArgumentError('Invalid peer public key', 'otherPublicKey');
    }
    return shared;
  }

  bool _isZero(Arena arena, Pointer<UnsignedChar> shared, int length) {
    final zeros = arena<Uint8>(length);
    return ssl.CRYPTO_memcmp(shared.cast(), zeros.cast(), length) == 0;
  }
}
