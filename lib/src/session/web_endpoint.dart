import 'dart:js_interop';

import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_assets.dart';
import 'package:diffie_hellman/src/session/web_protocol.dart';
import 'package:web/web.dart' as web;

final class SessionEndpoint implements Endpoint {
  final web.Worker _worker;

  factory SessionEndpoint(
    SessionFamily family,
    SessionWebAssets? assets,
    ReceiveReply onReply,
    void Function() onFailure,
  ) {
    if (assets == null || !web.window.isSecureContext) {
      throw UnsupportedError(
        'Web key agreement requires assets and a secure context',
      );
    }
    final worker = _url(assets.worker);
    final module = switch (assets) {
      EcdhWebAssets(:final module) => _url(module),
      DhWebAssets() => null,
    };
    try {
      return SessionEndpoint._(
        web.Worker(worker.toJS, web.WorkerOptions(type: 'module')),
        module,
        onReply,
        onFailure,
      );
    } catch (_) {
      throw UnsupportedError('Could not start the key agreement worker');
    }
  }

  static String _url(Uri uri) {
    if (!uri.isAbsolute ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.userInfo.isNotEmpty ||
        uri.origin != web.window.location.origin) {
      throw ArgumentError('Expected a same-origin asset URL', 'webAssets');
    }
    return uri.toString();
  }

  SessionEndpoint._(
    this._worker,
    String? module,
    ReceiveReply onReply,
    void Function() onFailure,
  ) {
    try {
      _worker.onmessage = (web.MessageEvent event) {
        try {
          final message = event.data as WebReply;
          onReply(message.id, message.decode());
        } catch (_) {
          onFailure();
        }
      }.toJS;
      _worker.onerror = (web.Event event) {
        event.preventDefault();
        onFailure();
      }.toJS;
      _worker.onmessageerror = (web.MessageEvent event) {
        onFailure();
      }.toJS;
      _worker.postMessage(module?.toJS);
    } catch (_) {
      terminate();
      rethrow;
    }
  }

  @override
  void send(int id, Request request) {
    final message = WebRequest.encode(id, request);
    try {
      _worker.postMessage(message);
    } finally {
      // dart2wasm may create a second, JavaScript-owned view.
      final copy = message.secret?.toDart;
      copy?.fillRange(0, copy.length, 0);
    }
  }

  @override
  void terminate() => _worker.terminate();
}
