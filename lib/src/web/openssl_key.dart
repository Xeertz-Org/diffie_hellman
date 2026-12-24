import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/web/hkdf.dart';
import 'package:diffie_hellman/src/web/openssl.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';
import 'package:diffie_hellman/src/web/openssl_provider.dart';
import 'package:diffie_hellman/src/web/pkcs8.dart';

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
        ssl.newKeyContext(0, arena.name(curve.algorithm), 0),
        (ssl, pointer) => ssl.freeKeyContext(pointer),
      );
      final key = arena.word(0);
      if (ssl.initGeneration(context) != 1 || ssl.generate(context, key) != 1) {
        ssl.freeKey(arena.read(key));
        arena.fail();
      }
      return OpenSslKey._adopt(arena, curve, arena.read(key));
    });
  }

  factory OpenSslKey.fromBytes(EcdhCurve curve, List<int> bytes) {
    final ssl = OpenSslProvider.require(curve);
    final length = curve.keyLength;
    if (bytes.length != length) {
      throw ArgumentError('Expected $length private key bytes', 'bytes');
    }
    return WasmArena.using(ssl, (arena) {
      final buffer = arena.privateBytes(bytes, length);
      final key = ssl.importPrivate(
        0,
        arena.name(curve.algorithm),
        0,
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
    final ssl = OpenSslProvider.require(expectedPublicKey.curve);
    return WasmArena.using(ssl, (arena) {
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
    WasmArena arena,
    EcdhCurve curve,
    int key, {
    EcdhPublicKey? expectedPublicKey,
  }) {
    if (key == 0) arena.fail();
    final ssl = arena.ssl;
    try {
      if (expectedPublicKey != null &&
          ssl.isKeyType(key, arena.name(curve.algorithm)) != 1) {
        Pkcs8.invalidKey(ssl);
      }
      final length = curve.keyLength;
      final written = arena.word(length);
      final buffer = arena.allocate(length);
      if (ssl.getPublicKey(key, buffer, written) != 1 ||
          arena.read(written) != length) {
        arena.fail();
      }
      final public = EcdhPublicKey.fromBytes(
        arena.view(buffer, length),
        curve: curve,
      );
      if (expectedPublicKey != null && public != expectedPublicKey) {
        Pkcs8.invalidKey(ssl);
      }
      return OpenSslKey._(ssl, key, public);
    } catch (_) {
      ssl.freeKey(key);
      rethrow;
    }
  }

  bool get isDisposed => _handle == 0;

  EcdhEncryptedPrivateKey exportEncryptedPrivateKey(Uint8List password) {
    if (isDisposed) throw StateError('The private key has been disposed');
    return WasmArena.using(
      _ssl,
      (arena) => Pkcs8.encrypt(arena, _handle, password),
    );
  }

  void dispose() {
    if (isDisposed) return;
    _ssl.freeKey(_handle);
    _handle = 0;
  }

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

    final length = peer.curve.keyLength;
    final other = arena.own(
      _ssl.importPublic(
        0,
        arena.name(peer.curve.algorithm),
        0,
        arena.bytes(peer.bytes),
        length,
      ),
      (ssl, pointer) => ssl.freeKey(pointer),
    );
    final written = arena.word(length);
    final shared = arena.allocate(length);
    final zeros = arena.allocate(length);
    arena.view(zeros, length).fillRange(0, length, 0);
    if (_ssl.setPeer(context, other) != 1 ||
        _ssl.agree(context, shared, written) != 1 ||
        arena.read(written) != length ||
        _ssl.compare(shared, zeros, length) == 0) {
      _ssl.clearError();
      throw ArgumentError('Invalid peer public key', 'otherPublicKey');
    }
    return shared;
  }
}
