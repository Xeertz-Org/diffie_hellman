import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/src/engines/dh_pkcs3_engine.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';
import 'package:diffie_hellman/src/keys/dh_private_key.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:diffie_hellman/src/session/dispatcher.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

final class DhDispatcher extends SessionDispatcher<DhPkcs3Engine> {
  @override
  Reply ready() {
    try {
      Random.secure();
    } on UnsupportedError {
      return const Reply(Status.unsupported);
    }
    return Reply(
      Status.ready,
      bytes: Uint8List.fromList([sessionProtocol, SessionFamily.dh.index]),
    );
  }

  @override
  DhPkcs3Engine open(Request request) {
    final domain = request.domain!;
    // Preserve the supplied private length, including an omitted length.
    // The engine resolves group defaults and validates the domain on use.
    final parameter = DhParameter.predefined(
      p: domain.p.toBigInt(),
      g: domain.g.toBigInt(),
      q: domain.q?.toBigInt(),
      l: domain.l,
    );
    if (request.operation == Operation.generate) {
      return DhPkcs3Engine.fromParameter(parameter)..generateKeyPair();
    }
    if (request.operation != Operation.importKey) {
      throw UnsupportedError('Expected a modular key pair');
    }
    return DhPkcs3Engine.fromKeyPair(
      DhKeyPair(
        privateKey: DhPrivateKey(
          request.secret!.toBigInt(),
          parameter: parameter,
        ),
        publicKey: DhPublicKey(
          request.publicKey!.toBigInt(),
          parameter: parameter,
        ),
      ),
    );
  }

  @override
  Uint8List publicBytes(DhPkcs3Engine engine) => engine.publicKey!.value
      .toBigEndianBytes(length: (engine.parameter.p.bitLength + 7) ~/ 8);

  @override
  void dispose(DhPkcs3Engine engine) {
    // Removing the engine drops the worker's reference. Dart BigInt is immutable.
  }

  @override
  Reply derive(DhPkcs3Engine engine, Request request) {
    final peer = DhPublicKey(
      request.publicKey!.toBigInt(),
      parameter: engine.parameter,
    );
    final second = request.secondInfo;
    if (second == null) {
      final result = engine.deriveKey(
        peer,
        salt: request.salt!,
        info: request.info!,
        length: request.length,
      );
      return Reply(Status.ok, bytes: result);
    }
    final keys = engine.deriveDirectionalKeys(
      peer,
      salt: request.salt!,
      sendInfo: request.info!,
      receiveInfo: second,
      length: request.length,
    );
    return Reply(Status.ok, bytes: keys.send, second: keys.receive);
  }
}
