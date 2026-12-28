import 'dart:typed_data';

import 'package:diffie_hellman/src/session/protocol.dart';

/// Keeps each private key in its owning isolate or worker.
abstract base class SessionDispatcher<E extends Object> {
  final _keys = <int, E>{};
  int _next = 1;

  Reply ready();

  E open(Request request);
  Uint8List publicBytes(E engine);
  Reply derive(E engine, Request request);
  void dispose(E engine);

  void dispatch(int id, Request request, ReceiveReply respond) {
    late final Reply reply;
    try {
      reply = _execute(request);
    } on UnsupportedError {
      reply = const Reply(Status.unsupported);
    } on ArgumentError {
      reply = const Reply(Status.invalid);
    } on StateError {
      reply = const Reply(Status.failed);
    } finally {
      request.clearSecret();
    }
    try {
      respond(id, reply);
    } finally {
      if (request.operation == Operation.derive ||
          request.operation == Operation.sharedSecret) {
        reply.bytes?.fillRange(0, reply.bytes!.length, 0);
        reply.second?.fillRange(0, reply.second!.length, 0);
      }
    }
  }

  Reply _execute(Request request) {
    final handle = request.handle;
    switch (request.operation) {
      case Operation.generate:
      case Operation.importKey:
        final engine = open(request);
        final id = _next++;
        _keys[id] = engine;
        return Reply(Status.ok, handle: id, bytes: publicBytes(engine));
      case Operation.close:
        final engine = _keys.remove(handle);
        if (engine != null) dispose(engine);
        return const Reply(Status.ok);
      case Operation.derive:
      case Operation.sharedSecret:
        final engine = _keys[handle];
        if (engine == null) return const Reply(Status.failed);
        return derive(engine, request);
    }
  }
}
