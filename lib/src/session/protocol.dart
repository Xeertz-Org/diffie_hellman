import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';

/// Change this when the message layout or the meaning of an operation changes.
const sessionProtocol = 4;

enum SessionFamily { dh, ecdh }

/// Unsigned, big-endian public parameters. Neither user-supplied key
/// objects nor their potentially stateful getters cross the worker boundary.
typedef Domain = ({Uint8List p, Uint8List g, Uint8List? q, int? l});

enum Operation { generate, importKey, derive, close, sharedSecret }

enum Status { ready, ok, unsupported, missing, integrity, invalid, failed }

/// Only copies owned by the sender cross the boundary. A generated private
/// key is represented by a worker-local handle throughout its lifetime.
final class Request {
  final Operation operation;
  final int handle;
  final EcdhCurve? curve;
  final Domain? domain;
  final int length;
  final Uint8List? publicKey;
  final Uint8List? secret;
  final Uint8List? salt;
  final Uint8List? info;
  final Uint8List? secondInfo;

  const Request(
    this.operation, {
    this.handle = 0,
    this.curve,
    this.domain,
    this.length = 0,
    this.publicKey,
    this.secret,
    this.salt,
    this.info,
    this.secondInfo,
  });

  void clearSecret() => secret?.fillRange(0, secret!.length, 0);
}

final class Reply {
  final Status status;
  final int handle;
  final Uint8List? bytes;
  final Uint8List? second;

  const Reply(this.status, {this.handle = 0, this.bytes, this.second});

  void check({Operation? operation}) {
    switch (status) {
      case Status.ready:
      case Status.ok:
        return;
      case Status.unsupported:
        throw UnsupportedError('The selected algorithm is unavailable');
      case Status.missing:
        throw UnsupportedError('Could not load the web module');
      case Status.integrity:
        throw StateError('The web module failed its integrity check');
      case Status.invalid:
        if (operation == Operation.derive ||
            operation == Operation.sharedSecret) {
          throw ArgumentError('Invalid peer public key', 'otherPublicKey');
        }
        throw ArgumentError('Invalid key agreement input');
      case Status.failed:
        throw StateError('The key operation failed');
    }
  }
}

typedef ReceiveReply = void Function(int id, Reply reply);

abstract interface class Endpoint {
  /// Must copy the message before returning, including any secret bytes.
  void send(int id, Request request);
  void terminate();
}
