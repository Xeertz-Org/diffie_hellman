import 'dart:isolate';

import 'package:diffie_hellman/src/session/dh_dispatcher.dart';
import 'package:diffie_hellman/src/session/dispatcher.dart';
import 'package:diffie_hellman/src/session/ecdh_dispatcher.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_assets.dart';

/// Use a top-level entry point so the isolate cannot capture client state.
void _run((SessionFamily, SendPort) startup) {
  final (family, parent) = startup;
  final SessionDispatcher<Object> dispatcher = switch (family) {
    SessionFamily.dh => DhDispatcher(),
    SessionFamily.ecdh => EcdhDispatcher(),
  };
  final port = ReceivePort();
  void reply(int id, Reply message) => parent.send((id, message));
  parent.send(port.sendPort);
  reply(0, dispatcher.ready());
  port.listen((event) {
    final (id, request) = event as (int, Request);
    dispatcher.dispatch(id, request, reply);
  });
}

final class SessionEndpoint implements Endpoint {
  final _port = ReceivePort();
  SendPort? _sender;
  Isolate? _isolate;
  bool _closed = false;

  SessionEndpoint(
    SessionFamily family,
    SessionWebAssets? assets,
    ReceiveReply onReply,
    void Function() onFailure,
  ) {
    _port.listen((event) {
      switch (event) {
        case SendPort sender:
          _sender = sender;
        case (int id, Reply reply):
          onReply(id, reply);
        default:
          onFailure();
      }
    });
    _start(family, onFailure);
  }

  Future<void> _start(SessionFamily family, void Function() onFailure) async {
    try {
      final child = await Isolate.spawn(
        _run,
        (family, _port.sendPort),
        debugName: 'diffie_hellman',
        onExit: _port.sendPort,
        onError: _port.sendPort,
      );
      if (_closed) {
        child.kill();
      } else {
        _isolate = child;
      }
    } on IsolateSpawnException {
      onFailure();
    }
  }

  @override
  void send(int id, Request request) => _sender!.send((id, request));

  @override
  void terminate() {
    _closed = true;
    _port.close();
    _isolate?.kill();
  }
}
