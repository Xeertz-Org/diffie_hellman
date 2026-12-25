import 'dart:typed_data';

import 'package:diffie_hellman/src/engines/ecdh_engine.dart';
import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/session/dispatcher.dart';
import 'package:diffie_hellman/src/session/protocol.dart';

final class EcdhDispatcher extends SessionDispatcher<EcdhEngine> {
  @override
  Reply ready() => Reply(
    Status.ready,
    bytes: Uint8List.fromList([
      sessionProtocol,
      SessionFamily.ecdh.index,
      for (final curve in EcdhCurve.values) EcdhEngine.supports(curve) ? 1 : 0,
    ]),
  );

  @override
  EcdhEngine open(Request request) => switch (request.operation) {
    Operation.generate => EcdhEngine.generate(
      request.curve!,
      exportable: request.exportable,
    ),
    Operation.importKey => EcdhEngine.fromPrivateKeyBytes(
      request.secret!,
      curve: request.curve!,
      exportable: request.exportable,
    ),
    Operation.restore => EcdhEngine.fromEncryptedPrivateKey(
      EcdhEncryptedPrivateKey.fromDer(request.backup!),
      password: request.secret!,
      expectedPublicKey: EcdhPublicKey.fromBytes(
        request.publicKey!,
        curve: request.curve!,
      ),
      exportable: request.exportable,
    ),
    _ => throw StateError('Expected a key operation'),
  };

  @override
  Uint8List publicBytes(EcdhEngine engine) => engine.publicKey.bytes;

  @override
  void dispose(EcdhEngine engine) => engine.dispose();

  @override
  Uint8List backup(EcdhEngine engine, Uint8List password) =>
      engine.exportEncryptedPrivateKey(password: password).toDer();

  @override
  Reply derive(EcdhEngine key, Request request) {
    final peer = EcdhPublicKey.fromBytes(request.publicKey!, curve: key.curve);
    final second = request.secondInfo;
    if (second == null) {
      final result = key.deriveKey(
        peer,
        salt: request.salt!,
        info: request.info!,
        length: request.length,
      );
      return Reply(Status.ok, bytes: result);
    }
    final keys = key.deriveDirectionalKeys(
      peer,
      salt: request.salt!,
      sendInfo: request.info!,
      receiveInfo: second,
      length: request.length,
    );
    return Reply(Status.ok, bytes: keys.send, second: keys.receive);
  }
}
