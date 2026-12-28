import 'dart:typed_data';

import 'package:diffie_hellman/src/engines/ecdh_inputs.dart';
import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/keys/directional_keys.dart';
import 'package:diffie_hellman/src/native/unsupported_key.dart'
    if (dart.library.js_interop) 'package:diffie_hellman/src/web/openssl_key.dart'
    if (dart.library.ffi) 'package:diffie_hellman/src/native/openssl_key.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';

/// One local key pair for elliptic-curve Diffie-Hellman.
///
/// Operations run synchronously in the calling isolate. Prefer this engine
/// for direct native calls when the caller already owns the execution context.
/// Use `EcdhSession` for browsers or background work.
///
/// Add `diffie_hellman_native` to the application to enable key agreement.
/// All constructors throw [UnsupportedError] if the selected curve is
/// unavailable. The engine never selects a different algorithm.
///
/// Generated private keys stay in OpenSSL. Only [deriveSharedSecret] returns
/// a raw shared secret. To reopen the same pair later, create its bytes with
/// [EcdhCurve.generatePrivateKeyBytes]. The engine cannot be sent to another
/// isolate. Share only [publicKey] with a peer.
/// Always call [dispose] in a `finally` block.
sealed class EcdhEngine {
  /// Whether this build can use at least one [EcdhCurve].
  static bool get isAvailable => EcdhCurve.values.any(supports);

  /// Whether the installed native library can use [curve].
  ///
  /// This check does not generate keys. It returns false on the web or when
  /// the optional native library is missing or incompatible.
  static bool supports(EcdhCurve curve) => OpenSslKey.supports(curve);

  final OpenSslKey _key;

  EcdhEngine._(this._key);

  factory EcdhEngine._forKey(OpenSslKey key) => switch (key.publicKey.curve) {
    EcdhCurve.x25519 => X25519Engine._(key),
    EcdhCurve.x448 => X448Engine._(key),
    EcdhCurve.p256 => P256Engine._(key),
  };

  /// Generates a fresh key pair on the [curve] selected by the protocol.
  factory EcdhEngine.generate(EcdhCurve curve) =>
      EcdhEngine._forKey(OpenSslKey.generate(curve));

  /// Imports raw RFC 7748 private [bytes] or a big-endian P-256 scalar.
  ///
  /// The caller retains the original bytes. Throws [ArgumentError] for an
  /// incorrect length, a non-byte value or a scalar outside 1 to n − 1.
  factory EcdhEngine.fromPrivateKeyBytes(
    List<int> bytes, {
    required EcdhCurve curve,
  }) => EcdhEngine._forKey(OpenSslKey.fromBytes(curve, bytes));

  /// The curve of this key pair.
  EcdhCurve get curve => publicKey.curve;

  /// The public key, which remains valid after [dispose].
  EcdhPublicKey get publicKey => _key.publicKey;

  /// Whether this engine has released its private key.
  bool get isDisposed => _key.isDisposed;

  /// Returns the raw shared secret for protocols that specify their own
  /// key derivation. Prefer [deriveKey] for application keys.
  ///
  /// Authenticate [otherPublicKey] first. The result is the RFC 7748 output
  /// or the 32-byte big-endian P-256 x-coordinate, including leading zeros.
  /// Do not use it directly as a key. Erase the returned bytes after use.
  /// Throws [ArgumentError] for an invalid peer or a different curve, and
  /// [StateError] after [dispose].
  Uint8List deriveSharedSecret(EcdhPublicKey otherPublicKey) {
    if (isDisposed) throw StateError('The private key has been disposed');
    checkPeerCurve(curve, otherPublicKey);
    return _key.deriveSharedSecret(otherPublicKey);
  }

  /// Derives [length] bytes with HKDF-SHA256. Keep the result private.
  ///
  /// Authenticate [otherPublicKey] first. Both parties must agree on [salt],
  /// [info] and [length]. The HKDF context is the two raw public keys in
  /// ascending lexicographic byte order, followed by [info]. Include the
  /// protocol, version and key purpose in [info].
  ///
  /// Throws [ArgumentError] for a mismatched curve, an invalid peer, non-byte
  /// values, [info] beyond [EcdhCurve.maxInfoLength] or a [length] outside
  /// 1..8160. Throws [StateError] after [dispose].
  Uint8List deriveKey(
    EcdhPublicKey otherPublicKey, {
    required List<int> salt,
    List<int> info = const [],
    int length = 32,
  }) {
    checkAgreement(curve, otherPublicKey, length, disposed: isDisposed);
    return _key
        .derive(
          otherPublicKey,
          salt: checkedBytes(salt, 'salt'),
          info: checkedInfo(curve, info),
          length: length,
        )
        .first;
  }

  /// Derives [length] bytes per direction with one key agreement.
  ///
  /// Each key equals [deriveKey] with the corresponding direction label.
  /// Supply distinct non-empty labels. Alice's [sendInfo] must be Bob's
  /// [receiveInfo] and vice versa. Both parties use the same session [salt].
  ///
  /// The limits and errors of [deriveKey] apply to each direction. Empty or
  /// identical labels throw [ArgumentError].
  EcdhDirectionalKeys deriveDirectionalKeys(
    EcdhPublicKey otherPublicKey, {
    required List<int> salt,
    required List<int> sendInfo,
    required List<int> receiveInfo,
    int length = 32,
  }) {
    checkAgreement(curve, otherPublicKey, length, disposed: isDisposed);
    final (send, receive) = checkedDirections(
      sendInfo,
      receiveInfo,
      maxLength: curve.maxInfoLength,
    );
    final keys = _key.derive(
      otherPublicKey,
      salt: checkedBytes(salt, 'salt'),
      info: send,
      secondInfo: receive,
      length: length,
    );
    return directionalKeys(keys.first, keys.second!);
  }

  /// Releases the private key immediately. Safe to call more than once.
  void dispose() => _key.dispose();
}

/// X25519 key agreement with a 32-byte public key.
final class X25519Engine extends EcdhEngine {
  X25519Engine._(super.key) : super._();

  /// Generates a fresh private key inside OpenSSL.
  X25519Engine.generate() : this._(OpenSslKey.generate(EcdhCurve.x25519));

  /// Imports 32 raw RFC 7748 private bytes. Protect and erase the caller's
  /// copy separately. Prefer [X25519Engine.generate] for new keys.
  X25519Engine.fromPrivateKeyBytes(List<int> bytes)
    : this._(OpenSslKey.fromBytes(EcdhCurve.x25519, bytes));
}

/// X448 key agreement with a 56-byte public key.
final class X448Engine extends EcdhEngine {
  X448Engine._(super.key) : super._();

  /// Generates a fresh private key inside OpenSSL.
  X448Engine.generate() : this._(OpenSslKey.generate(EcdhCurve.x448));

  /// Imports 56 raw RFC 7748 private bytes. Protect and erase the caller's
  /// copy separately. Prefer [X448Engine.generate] for new keys.
  X448Engine.fromPrivateKeyBytes(List<int> bytes)
    : this._(OpenSslKey.fromBytes(EcdhCurve.x448, bytes));
}

/// NIST P-256 key agreement with a 65-byte uncompressed public key.
final class P256Engine extends EcdhEngine {
  P256Engine._(super.key) : super._();

  /// Generates a fresh private key inside OpenSSL.
  P256Engine.generate() : this._(OpenSslKey.generate(EcdhCurve.p256));

  /// Imports a 32-byte big-endian scalar in the range 1 to n − 1.
  /// Protect and erase the caller's copy separately.
  P256Engine.fromPrivateKeyBytes(List<int> bytes)
    : this._(OpenSslKey.fromBytes(EcdhCurve.p256, bytes));
}

/// Sending and receiving keys for the local peer. Keep both keys private.
final class EcdhDirectionalKeys implements DirectionalKeys {
  /// The outgoing key, equal to the other peer's incoming key.
  @override
  final Uint8List send;

  /// The incoming key, equal to the other peer's outgoing key.
  @override
  final Uint8List receive;

  EcdhDirectionalKeys._({required this.send, required this.receive});

  @override
  String toString() => 'EcdhDirectionalKeys';
}

// Both engines create results. Keep construction private to the package.
EcdhDirectionalKeys directionalKeys(Uint8List send, Uint8List receive) =>
    EcdhDirectionalKeys._(send: send, receive: receive);
