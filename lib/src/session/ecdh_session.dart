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
/// A session never exports its private key. To reopen the same pair later,
/// create its bytes with [EcdhCurve.generatePrivateKeyBytes].
///
/// Inputs are copied before the operation returns its future. Always await
/// [dispose] in a `finally` block. Share the public key, not the session.
final class EcdhSession
    extends KeyAgreementSession<EcdhPublicKey, EcdhDirectionalKeys> {
  EcdhSession._(super.owner, super.publicKey) : super._();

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

  /// Generates a fresh private key inside OpenSSL.
  static Future<EcdhSession> generate(
    EcdhCurve curve, {
    EcdhWebAssets? webAssets,
  }) => _open(Request(Operation.generate, curve: curve), webAssets);

  /// Imports raw RFC 7748 private bytes. Erase the caller's copy after use.
  static Future<EcdhSession> fromPrivateKeyBytes(
    List<int> bytes, {
    required EcdhCurve curve,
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
      Request(Operation.importKey, curve: curve, secret: copy),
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
}
