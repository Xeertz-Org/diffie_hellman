import 'dart:async';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/session/native_endpoint.dart'
    if (dart.library.js_interop) 'package:diffie_hellman/src/session/web_endpoint.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_assets.dart';

typedef _Location = (SessionFamily, Uri?, Uri?);

/// Concurrent opens share initialization. An old handle never reconnects to
/// a replacement worker, even if both workers issue the same handle number.
final class SessionClient {
  static final _clients = <_Location, SessionClient>{};
  static const _timeout = Duration(seconds: 30);

  // Checking both primes in a custom domain takes many modular powers.
  static const _validationTimeout = Duration(minutes: 10);

  final _Location _location;
  final _pending = <int, (Completer<Reply>, Duration)>{};
  late final Endpoint _endpoint;
  late final Future<Reply> _ready;
  Timer? _timer;
  int _next = 1;
  int _users = 0;
  bool _closed = false;

  bool get isClosed => _closed;

  SessionClient._(this._location, SessionWebAssets? assets) {
    final ready = Completer<Reply>();
    _pending[0] = (ready, _timeout);
    _endpoint = SessionEndpoint(_location.$1, assets, _receive, _fail);
    // Error futures cannot cross Dart error zones. Each waiter translates
    // the shared reply to an exception in its own zone.
    _ready = ready.future;
    _armTimeout();
  }

  static Future<SessionClient> acquire(
    SessionFamily family,
    SessionWebAssets? assets, {
    EcdhCurve? curve,
  }) async {
    const web = bool.fromEnvironment('dart.library.js_interop');
    final key = (
      family,
      web ? assets?.worker : null,
      web && assets is EcdhWebAssets ? assets.module : null,
    );
    final client = _clients.putIfAbsent(
      key,
      () => SessionClient._(key, assets),
    );
    client._users++;
    try {
      final ready = await client._ready;
      ready.check();
      final capabilities = ready.bytes;
      if (ready.handle != 0 ||
          ready.second != null ||
          capabilities == null ||
          capabilities.length !=
              (family == SessionFamily.dh ? 2 : 2 + EcdhCurve.values.length) ||
          capabilities[0] != sessionProtocol ||
          capabilities[1] != family.index) {
        throw UnsupportedError('Incompatible key agreement worker');
      }
      if (client._closed ||
          (curve != null && capabilities[curve.index + 2] != 1)) {
        throw UnsupportedError('Key agreement is unavailable');
      }
      return client;
    } catch (_) {
      client.release();
      rethrow;
    }
  }

  Future<Reply> request(Request message, {bool customGroup = false}) async {
    if (_closed) {
      message.clearSecret();
      throw StateError('The key agreement worker stopped');
    }
    final id = _next++;
    final pending = Completer<Reply>();
    _pending[id] = (pending, customGroup ? _validationTimeout : _timeout);
    if (_pending.length == 1) _armTimeout();
    try {
      _endpoint.send(id, message);
    } catch (_) {
      _fail();
    } finally {
      message.clearSecret();
    }
    final response = await pending.future;
    response.check(operation: message.operation);
    if (!_matches(message, response)) invalidReply();
    return response;
  }

  Never invalidReply() {
    _fail();
    throw StateError('Unexpected key agreement response');
  }

  // Never return partial keys or keep using a mismatched worker.
  static bool _matches(Request request, Reply reply) {
    final size = reply.bytes?.length;
    final second = reply.second?.length;
    return switch (request.operation) {
      Operation.generate || Operation.importKey =>
        reply.handle > 0 &&
            size ==
                (request.curve?.publicKeyLength ?? request.domain!.p.length) &&
            second == null,
      Operation.sharedSecret =>
        reply.handle == 0 && size == request.length && second == null,
      Operation.derive =>
        reply.handle == 0 &&
            size == request.length &&
            second == (request.secondInfo == null ? null : request.length),
      Operation.close => reply.handle == 0 && size == null && second == null,
    };
  }

  // Time out an unresponsive worker, not a healthy queue of requests.
  void _armTimeout() {
    _timer?.cancel();
    _timer = _pending.isEmpty ? null : Timer(_pending.values.first.$2, _fail);
  }

  void _receive(int id, Reply reply) {
    if (_closed) return;
    if (!_pending.containsKey(id) ||
        (id == 0 && reply.status == Status.ok) ||
        (id != 0 && reply.status == Status.ready)) {
      _fail();
      return;
    }
    _pending.remove(id)!.$1.complete(reply);
    _armTimeout();
  }

  void _fail() {
    if (_closed) return;
    _shutdown();
    for (final entry in _pending.entries) {
      entry.value.$1.complete(
        entry.key == 0
            ? const Reply(Status.unsupported)
            : const Reply(Status.failed),
      );
    }
    _pending.clear();
  }

  Future<void> close(int handle) async {
    try {
      if (!_closed) await request(Request(Operation.close, handle: handle));
    } catch (_) {
      // If the worker cannot confirm disposal, discard it and all its keys.
      _fail();
    } finally {
      release();
    }
  }

  void release() {
    if (--_users == 0 && !_closed) _shutdown();
  }

  void _shutdown() {
    _closed = true;
    _clients.remove(_location);
    _timer?.cancel();
    _endpoint.terminate();
  }
}
