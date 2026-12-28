import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/web/hkdf.dart';
import 'package:diffie_hellman/src/web/openssl.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';
import 'package:diffie_hellman/src/web/openssl_provider.dart';
import 'package:diffie_hellman/src/web/p256.dart';

/// Sole owner of an EVP_PKEY in the worker's WebAssembly module.
final class OpenSslKey {
  static void initialize(JSObject module) => OpenSslProvider.initialize(module);

  static bool supports(EcdhCurve curve) => OpenSslProvider.supports(curve);

  final OpenSsl _ssl;
  final EcdhPublicKey publicKey;
  int _handle;

  OpenSslKey._(this._ssl, this._handle, this.publicKey);

  factory OpenSslKey.generate(EcdhCurve curve) {
    final ssl = OpenSslProvider.require(curve);
    return WasmArena.using(ssl, (arena) {
      final context = arena.own(
        ssl.newKeyContext(0, arena.name(curve.keyManagement), 0),
        (ssl, pointer) => ssl.freeKeyContext(pointer),
      );
      final key = arena.word(0);
      if (ssl.initGeneration(context) != 1 ||
          (curve == EcdhCurve.p256 &&
              ssl.setParameters(context, p256Parameters(arena)) != 1) ||
          ssl.generate(context, key) != 1) {
        ssl.freeKey(arena.read(key));
        arena.fail();
      }
      return OpenSslKey._adopt(arena, curve, arena.read(key));
    });
  }

  factory OpenSslKey.fromBytes(EcdhCurve curve, List<int> bytes) {
    final ssl = OpenSslProvider.require(curve);
    final length = curve.privateKeyLength;
    if (bytes.length != length) {
      throw ArgumentError('Expected $length private key bytes', 'bytes');
    }
    return WasmArena.using(ssl, (arena) {
      final buffer = arena.privateBytes(bytes, length);
      final key = curve == EcdhCurve.p256
          ? importP256(arena, buffer, private: true)
          : ssl.importPrivate(
              0,
              arena.name(curve.algorithm),
              0,
              buffer,
              length,
            );
      return OpenSslKey._adopt(arena, curve, key);
    });
  }

  factory OpenSslKey._adopt(WasmArena arena, EcdhCurve curve, int key) {
    if (key == 0) arena.fail();
    final ssl = arena.ssl;
    try {
      final length = curve.publicKeyLength;
      final written = arena.word(length);
      final buffer = arena.allocate(length);
      final result = curve == EcdhCurve.p256
          ? ssl.getOctets(
              key,
              arena.name(publicKeyParameter),
              buffer,
              length,
              written,
            )
          : ssl.getPublicKey(key, buffer, written);
      if (result != 1 || arena.read(written) != length) {
        arena.fail();
      }
      final public = EcdhPublicKey.fromBytes(
        arena.view(buffer, length),
        curve: curve,
      );
      return OpenSslKey._(ssl, key, public);
    } catch (_) {
      ssl.freeKey(key);
      rethrow;
    }
  }

  bool get isDisposed => _handle == 0;

  void dispose() {
    if (isDisposed) return;
    _ssl.freeKey(_handle);
    _handle = 0;
  }

  Uint8List deriveSharedSecret(EcdhPublicKey peer) =>
      WasmArena.using(_ssl, (arena) {
        final shared = _agree(arena, peer);
        return Uint8List.fromList(
          arena.view(shared, peer.curve.sharedSecretLength),
        );
      });

  DerivedKeys derive(
    EcdhPublicKey peer, {
    required Uint8List salt,
    required Uint8List info,
    Uint8List? secondInfo,
    required int length,
  }) => WasmArena.using(_ssl, (arena) {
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

  int _agree(WasmArena arena, EcdhPublicKey peer) {
    if (isDisposed) throw StateError('The private key has been disposed');
    final context = arena.own(
      _ssl.newAgreementContext(0, _handle, 0),
      (ssl, pointer) => ssl.freeKeyContext(pointer),
    );
    if (_ssl.initAgreement(context) != 1) arena.fail();

    final length = peer.curve.sharedSecretLength;
    final buffer = arena.bytes(peer.bytes);
    final other = arena.own(
      peer.curve == EcdhCurve.p256
          ? importP256(arena, buffer, private: false)
          : _ssl.importPublic(
              0,
              arena.name(peer.curve.algorithm),
              0,
              buffer,
              peer.bytes.length,
            ),
      (ssl, pointer) => ssl.freeKey(pointer),
    );
    final written = arena.word(length);
    final shared = arena.allocate(length);
    if (_ssl.setPeer(context, other) != 1 ||
        _ssl.agree(context, shared, written) != 1 ||
        arena.read(written) != length ||
        (peer.curve != EcdhCurve.p256 && _isZero(arena, shared, length))) {
      _ssl.clearError();
      throw ArgumentError('Invalid peer public key', 'otherPublicKey');
    }
    return shared;
  }

  bool _isZero(WasmArena arena, int shared, int length) {
    final zeros = arena.allocate(length);
    arena.view(zeros, length).fillRange(0, length, 0);
    return _ssl.compare(shared, zeros, length) == 0;
  }
}
