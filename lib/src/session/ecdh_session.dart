part of 'key_agreement_session.dart';

/// One asynchronously managed key pair for elliptic-curve Diffie-Hellman.
///
/// The owner is a dedicated Dart isolate on native platforms and a Web Worker
/// in browsers. Concurrent sessions share a worker, never a private key.
/// Add `diffie_hellman_native` to the application. In browsers, supply
/// [EcdhWebAssets] from the same package on a secure, same-origin page.
/// Browsers require this asynchronous interface for X25519 and X448.
/// For direct, synchronous calls on native platforms use [EcdhEngine].
///
/// Inputs are copied before the operation returns its future. Always await
/// [dispose] in a `finally` block. Share the public key, not the session.
final class EcdhSession
    extends KeyAgreementSession<EcdhPublicKey, EcdhDirectionalKeys> {
  final bool _exportable;

  EcdhSession._(super.owner, super.publicKey, this._exportable) : super._();

  /// Checks whether a session is available for [curve] without generating a key.
  ///
  /// On native platforms this checks [EcdhEngine.supports] without starting
  /// an isolate. In a browser it can load the worker and OpenSSL module from
  /// [webAssets]. Returns false when support is unavailable or browser assets
  /// are omitted. An invalid asset URL throws [ArgumentError].
  ///
  /// Use this check to offer optional curves. If the curve is required,
  /// call [generate] directly and handle any failure there.
  static Future<bool> supports(
    EcdhCurve curve, {
    EcdhWebAssets? webAssets,
  }) async {
    if (!const bool.fromEnvironment('dart.library.js_interop')) {
      return EcdhEngine.supports(curve);
    }
    return KeyAgreementSession._supports(
      SessionFamily.ecdh,
      webAssets,
      curve: curve,
    );
  }

  /// Generates a fresh private key inside OpenSSL. Set [exportable] only
  /// when an encrypted backup is required.
  static Future<EcdhSession> generate(
    EcdhCurve curve, {
    bool exportable = false,
    EcdhWebAssets? webAssets,
  }) => _open(
    Request(Operation.generate, curve: curve, exportable: exportable),
    webAssets,
  );

  /// Imports raw RFC 7748 private bytes. Erase the caller's copy after use.
  static Future<EcdhSession> fromPrivateKeyBytes(
    List<int> bytes, {
    required EcdhCurve curve,
    bool exportable = false,
    EcdhWebAssets? webAssets,
  }) async {
    if (bytes.length != curve.keyLength) {
      throw ArgumentError(
        'Expected ${curve.keyLength} private key bytes',
        'bytes',
      );
    }
    final copy = Uint8List(curve.keyLength);
    try {
      copyBytes(bytes, copy, 'bytes');
    } catch (_) {
      copy.fillRange(0, copy.length, 0);
      rethrow;
    }
    return _open(
      Request(
        Operation.importKey,
        curve: curve,
        exportable: exportable,
        secret: copy,
      ),
      webAssets,
    );
  }

  /// Opens encrypted PKCS#8 and verifies the trusted [expectedPublicKey].
  /// Protect the backup against modification. Erase the caller's [password].
  /// A wrong password or identity fails with [FormatException].
  static Future<EcdhSession> fromEncryptedPrivateKey(
    EcdhEncryptedPrivateKey backup, {
    required Uint8List password,
    required EcdhPublicKey expectedPublicKey,
    bool exportable = false,
    EcdhWebAssets? webAssets,
  }) async {
    EcdhEncryptedPrivateKeyCodec.checkPassword(password);
    return _open(
      Request(
        Operation.restore,
        curve: expectedPublicKey.curve,
        exportable: exportable,
        publicKey: expectedPublicKey.bytes,
        backup: backup.toDer(),
        secret: Uint8List.fromList(password),
      ),
      webAssets,
    );
  }

  static Future<EcdhSession> _open(Request request, EcdhWebAssets? assets) =>
      KeyAgreementSession._open(
        SessionFamily.ecdh,
        request,
        assets,
        (owner, bytes) => EcdhSession._(
          owner,
          EcdhPublicKey.fromBytes(bytes, curve: request.curve!),
          request.exportable,
        ),
      );

  /// The curve agreed by the protocol.
  EcdhCurve get curve => publicKey.curve;

  @override
  int get _maxInfoLength => curve.maxInfoLength;

  @override
  Uint8List _peerBytes(EcdhPublicKey peer) {
    checkPeerCurve(curve, peer);
    return peer.bytes;
  }

  @override
  EcdhDirectionalKeys _keys(Uint8List send, Uint8List receive) =>
      directionalKeys(send, receive);

  /// Whether an encrypted backup can currently be requested.
  bool get isExportable => _exportable && !isDisposed;

  /// Makes a password-protected PKCS#8 backup. See
  /// [EcdhEngine.exportEncryptedPrivateKey] for storage requirements.
  Future<EcdhEncryptedPrivateKey> exportEncryptedPrivateKey({
    required Uint8List password,
  }) async {
    if (!isExportable) throw StateError('Private key export is unavailable');
    EcdhEncryptedPrivateKeyCodec.checkPassword(password);
    final reply = await _owner.client.request(
      Request(
        Operation.backup,
        handle: _owner.handle,
        secret: Uint8List.fromList(password),
      ),
    );
    try {
      return EcdhEncryptedPrivateKey.fromDer(reply.bytes!);
    } on FormatException {
      // Unlike caller-provided backups, a worker's own export must be valid.
      _owner.client.invalidReply();
    }
  }
}
