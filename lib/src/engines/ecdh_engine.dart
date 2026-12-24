import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/native/unsupported_key.dart'
    if (dart.library.ffi) 'package:diffie_hellman/src/native/openssl_key.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';

/// One local key pair for elliptic-curve Diffie-Hellman.
///
/// Add `diffie_hellman_native` to the application to enable key agreement.
/// All constructors throw [UnsupportedError] if the selected curve is
/// unavailable. The engine never selects a different algorithm.
///
/// Generated private keys and raw shared secrets stay in native memory. The engine
/// cannot be sent to another isolate. Share only [publicKey] with a peer.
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
  final bool _exportable;

  EcdhEngine._(this._key, this._exportable);

  factory EcdhEngine._forKey(OpenSslKey key, bool exportable) =>
      switch (key.publicKey.curve) {
        EcdhCurve.x25519 => X25519Engine._(key, exportable),
        EcdhCurve.x448 => X448Engine._(key, exportable),
      };

  /// Generates a fresh key pair on the [curve] selected by the protocol.
  ///
  /// Set [exportable] only if you need [exportEncryptedPrivateKey].
  factory EcdhEngine.generate(EcdhCurve curve, {bool exportable = false}) =>
      EcdhEngine._forKey(OpenSslKey.generate(curve), exportable);

  /// Imports raw RFC 7748 private [bytes] and derives the public key.
  ///
  /// The caller retains the original bytes. Set [exportable] to migrate them
  /// to encrypted PKCS#8. Throws [ArgumentError] for an incorrect length or a
  /// value outside the byte range.
  factory EcdhEngine.fromPrivateKeyBytes(
    List<int> bytes, {
    required EcdhCurve curve,
    bool exportable = false,
  }) => EcdhEngine._forKey(OpenSslKey.fromBytes(curve, bytes), exportable);

  /// Opens an encrypted PKCS#8 key and checks it against [expectedPublicKey].
  ///
  /// Obtain the local public key from a trusted source. Protect the stored
  /// backup against modification. The password must contain 1..1024 bytes.
  /// Only set [exportable] to make another encrypted backup.
  ///
  /// Throws [ArgumentError] for a password outside the size limits and
  /// [FormatException] if decryption or identity verification fails.
  /// This operation is intentionally slow. Use a worker isolate in Flutter.
  factory EcdhEngine.fromEncryptedPrivateKey(
    EcdhEncryptedPrivateKey backup, {
    required Uint8List password,
    required EcdhPublicKey expectedPublicKey,
    bool exportable = false,
  }) => EcdhEngine._forKey(
    OpenSslKey.fromEncryptedPrivateKey(backup, password, expectedPublicKey),
    exportable,
  );

  /// The curve of this key pair.
  EcdhCurve get curve => publicKey.curve;

  /// The public key, which remains valid after [dispose].
  EcdhPublicKey get publicKey => _key.publicKey;

  /// Whether this engine has released its private key.
  bool get isDisposed => _key.isDisposed;

  /// Whether this engine can currently make an encrypted backup.
  bool get isExportable => _exportable && !isDisposed;

  /// Encrypts the private key in OpenSSL with a fresh salt and initialization
  /// vector. The encrypted PKCS#8 file needs integrity-protected storage.
  ///
  /// Use a strong, independently protected [password] of 1..1024 bytes.
  /// The caller owns and should erase the password after use. This operation
  /// is intentionally slow. Use a worker isolate in Flutter.
  ///
  /// Throws [ArgumentError] for a password outside the size limits and
  /// [StateError] unless export was enabled and the key is still available.
  EcdhEncryptedPrivateKey exportEncryptedPrivateKey({
    required Uint8List password,
  }) {
    if (!_exportable) throw StateError('Private key export was not enabled');
    return _key.exportEncryptedPrivateKey(password);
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
    _checkAgreement(otherPublicKey, length);
    return _key
        .derive(
          otherPublicKey,
          salt: checkedBytes(salt, 'salt'),
          info: _info(info, 'info'),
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
    _checkAgreement(otherPublicKey, length);
    final send = _info(sendInfo, 'sendInfo', direction: true);
    final receive = _info(receiveInfo, 'receiveInfo', direction: true);
    if (compareBytes(send, receive) == 0) {
      throw ArgumentError('Direction labels must differ', 'receiveInfo');
    }
    final keys = _key.derive(
      otherPublicKey,
      salt: checkedBytes(salt, 'salt'),
      info: send,
      secondInfo: receive,
      length: length,
    );
    return EcdhDirectionalKeys._(send: keys.first, receive: keys.second!);
  }

  /// Releases the private key immediately. Safe to call more than once.
  void dispose() => _key.dispose();

  Uint8List _info(List<int> bytes, String name, {bool direction = false}) =>
      checkedBytes(
        bytes,
        name,
        maxLength: curve.maxInfoLength,
        requireNonEmpty: direction,
      );

  void _checkAgreement(EcdhPublicKey peer, int length) {
    if (isDisposed) throw StateError('The private key has been disposed');
    if (peer.curve != curve) {
      throw ArgumentError('Expected a key on the same curve', 'otherPublicKey');
    }
    // RFC 5869 section 2.3 limits expansion to 255 SHA-256 blocks.
    if (length < 1 || length > 255 * 32) {
      throw RangeError.range(length, 1, 255 * 32, 'length');
    }
  }
}

/// X25519 key agreement with a 32-byte public key.
final class X25519Engine extends EcdhEngine {
  X25519Engine._(super.key, super.exportable) : super._();

  /// Generates a fresh private key inside OpenSSL.
  X25519Engine.generate({bool exportable = false})
    : this._(OpenSslKey.generate(EcdhCurve.x25519), exportable);

  /// Imports 32 raw RFC 7748 private bytes. Protect and erase the caller's
  /// copy separately. Prefer [X25519Engine.generate] for new keys.
  X25519Engine.fromPrivateKeyBytes(List<int> bytes, {bool exportable = false})
    : this._(OpenSslKey.fromBytes(EcdhCurve.x25519, bytes), exportable);
}

/// X448 key agreement with a 56-byte public key.
final class X448Engine extends EcdhEngine {
  X448Engine._(super.key, super.exportable) : super._();

  /// Generates a fresh private key inside OpenSSL.
  X448Engine.generate({bool exportable = false})
    : this._(OpenSslKey.generate(EcdhCurve.x448), exportable);

  /// Imports 56 raw RFC 7748 private bytes. Protect and erase the caller's
  /// copy separately. Prefer [X448Engine.generate] for new keys.
  X448Engine.fromPrivateKeyBytes(List<int> bytes, {bool exportable = false})
    : this._(OpenSslKey.fromBytes(EcdhCurve.x448, bytes), exportable);
}

/// Sending and receiving keys for the local peer. Keep both keys private.
final class EcdhDirectionalKeys {
  /// The outgoing key, equal to the other peer's incoming key.
  final Uint8List send;

  /// The incoming key, equal to the other peer's outgoing key.
  final Uint8List receive;

  EcdhDirectionalKeys._({required this.send, required this.receive});

  @override
  String toString() => 'EcdhDirectionalKeys';
}
