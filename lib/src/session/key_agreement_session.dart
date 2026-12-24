import 'dart:async';
import 'dart:typed_data';

import 'package:diffie_hellman/src/engines/dh_pkcs3_engine.dart';
import 'package:diffie_hellman/src/engines/ecdh_engine.dart';
import 'package:diffie_hellman/src/engines/ecdh_inputs.dart';
import 'package:diffie_hellman/src/groups/dh_group.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/codec/ecdh_encrypted_private_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:diffie_hellman/src/keys/directional_keys.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/session/client.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_assets.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

part 'dh_session.dart';
part 'ecdh_session.dart';

/// One local key pair managed by a background Dart isolate or Web Worker.
///
/// Use [DhSession] for finite fields or [EcdhSession] for elliptic curves.
/// [PublicKey] fixes the peer key type and [Keys] the directional result.
/// A session does not exchange or authenticate public keys for the caller.
///
/// Prefer a session for work that could block a user interface. An engine
/// running in an isolate you already manage avoids worker startup and
/// message passing. Both use the same derivation for a given algorithm.
/// Keep one session for the lifetime of the local pair. A new pair needs
/// a new session.
///
/// Inputs are copied before each call returns its future. Concurrent sessions
/// may share a worker but have independent key handles. Keep the session in
/// its creating isolate and always await [dispose] in a `finally` block.
@pragma('vm:isolate-unsendable')
abstract base class KeyAgreementSession<
  PublicKey extends Object,
  Keys extends DirectionalKeys
> {
  static final _finalizer = Finalizer<_Owner>((owner) {
    unawaited(owner.close());
  });

  final _Owner _owner;
  Future<void>? _closing;

  /// The local public key. Remains usable after [dispose].
  final PublicKey publicKey;

  KeyAgreementSession._(this._owner, this.publicKey) {
    _finalizer.attach(this, _owner, detach: this);
  }

  static Future<bool> _supports(
    SessionFamily family,
    SessionWebAssets? assets, {
    EcdhCurve? curve,
  }) async {
    try {
      final client = await SessionClient.acquire(family, assets, curve: curve);
      // A caller that immediately awaits generate can reuse the ready worker.
      Timer.run(client.release);
      return true;
    } on UnsupportedError {
      return false;
    } on StateError {
      return false;
    }
  }

  static Future<S>
  _open<S extends KeyAgreementSession<Object, DirectionalKeys>>(
    SessionFamily family,
    Request request,
    SessionWebAssets? assets,
    S Function(_Owner, Uint8List) create, {
    bool customGroup = false,
  }) async {
    SessionClient? client;
    try {
      client = await SessionClient.acquire(
        family,
        assets,
        curve: request.curve,
      );
      final reply = await client.request(request, customGroup: customGroup);
      final owner = _Owner(client, reply.handle);
      try {
        return create(owner, reply.bytes!);
      } catch (_) {
        client.invalidReply();
      }
    } catch (_) {
      client?.release();
      rethrow;
    } finally {
      request.clearSecret();
    }
  }

  /// Whether the session has stopped accepting new requests.
  bool get isDisposed => _closing != null || _owner.client.isClosed;

  int? get _maxInfoLength;
  Uint8List _peerBytes(PublicKey peer);
  Keys _keys(Uint8List send, Uint8List receive);

  /// Derives 1 to 8160 bytes with the same HKDF-SHA256 context as the
  /// corresponding engine. Authenticate [otherPublicKey] first.
  ///
  /// Agree on [salt], [info] and [length] with the peer. Include the protocol
  /// version and key purpose in [info]. Elliptic curves also bind both public
  /// keys and limit the label to [EcdhCurve.maxInfoLength].
  ///
  /// Throws [ArgumentError] for an invalid peer, length or byte sequence and
  /// [StateError] after disposal or worker failure.
  Future<Uint8List> deriveKey(
    PublicKey otherPublicKey, {
    required List<int> salt,
    List<int> info = const [],
    int length = 32,
  }) async {
    final peer = _checkPeer(otherPublicKey, length);
    final reply = await _derive(
      peer,
      length,
      checkedBytes(salt, 'salt'),
      checkedBytes(info, 'info', maxLength: _maxInfoLength),
    );
    return reply.bytes!;
  }

  /// Derives a sending and a receiving key with a single agreement.
  ///
  /// Each key equals [deriveKey] with the corresponding direction label.
  /// Supply distinct, non-empty labels. Swap [sendInfo] and [receiveInfo]
  /// at the peer, keeping [salt] and [length] identical. The same peer and
  /// length checks apply. Invalid labels throw [ArgumentError].
  Future<Keys> deriveDirectionalKeys(
    PublicKey otherPublicKey, {
    required List<int> salt,
    required List<int> sendInfo,
    required List<int> receiveInfo,
    int length = 32,
  }) async {
    final peer = _checkPeer(otherPublicKey, length);
    final (send, receive) = checkedDirections(
      sendInfo,
      receiveInfo,
      maxLength: _maxInfoLength,
    );
    final reply = await _derive(
      peer,
      length,
      checkedBytes(salt, 'salt'),
      send,
      receive,
    );
    return _keys(reply.bytes!, reply.second!);
  }

  Uint8List _checkPeer(PublicKey peer, int length) {
    if (isDisposed) throw StateError('The private key has been disposed');
    final bytes = _peerBytes(peer);
    checkDerivedLength(length);
    return bytes;
  }

  Future<Reply> _derive(
    Uint8List peer,
    int length,
    Uint8List salt,
    Uint8List info, [
    Uint8List? second,
  ]) {
    // Caller-supplied key or list getters can re-enter dispose.
    if (isDisposed) throw StateError('The private key has been disposed');
    return _owner.client.request(
      Request(
        Operation.derive,
        handle: _owner.handle,
        publicKey: peer,
        length: length,
        salt: salt,
        info: info,
        secondInfo: second,
      ),
    );
  }

  /// Rejects new requests immediately and waits for submitted work before
  /// releasing this key. Safe to call repeatedly. Losing the worker invalidates
  /// every session sharing it. A new worker cannot recover those keys.
  Future<void> dispose() {
    _finalizer.detach(this);
    return _closing ??= _owner.close();
  }
}

final class _Owner {
  final SessionClient client;
  final int handle;

  _Owner(this.client, this.handle);

  Future<void> close() => client.close(handle);
}
