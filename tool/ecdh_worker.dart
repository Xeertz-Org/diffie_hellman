// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:js_interop';

import 'package:diffie_hellman/src/session/ecdh_dispatcher.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_protocol.dart';
import 'package:diffie_hellman/src/web/module.dart';
import 'package:diffie_hellman/src/web/openssl_key.dart';
import 'package:web/web.dart' as web;

// Supplied by the maintainer build. The module is never instantiated until
// its exact length and SHA-256 match the worker bundled alongside it.
const _size = int.fromEnvironment('diffie_hellman.wasm.size');
const _digest = String.fromEnvironment('diffie_hellman.wasm.sha256');

@JS('createCrypto')
external JSPromise<JSObject> _createCrypto(_Options options);

extension type _Options._(JSObject _) implements JSObject {
  external _Options({required JSUint8Array wasmBinary});
}

final _worker = globalContext as web.DedicatedWorkerGlobalScope;

void _reply(int id, Reply message) =>
    _worker.postMessage(WebReply.encode(id, message));

void main() {
  _worker.onmessage = (web.MessageEvent event) {
    _worker.onmessage = null;
    _initialize((event.data as JSString).toDart);
  }.toJS;
}

Future<void> _initialize(String url) async {
  try {
    final module = await _load(url);
    if (module == null) {
      _reply(0, const Reply(Status.integrity));
      return;
    }
    final ssl = await _createCrypto(_Options(wasmBinary: module)).toDart;
    OpenSslKey.initialize(ssl);
    final dispatcher = EcdhDispatcher();
    _worker.onmessage = (web.MessageEvent event) {
      final request = event.data as WebRequest;
      dispatcher.dispatch(request.id, request.decode(), _reply);
    }.toJS;
    _reply(0, dispatcher.ready());
  } on UnsupportedError {
    _reply(0, const Reply(Status.unsupported));
  } catch (_) {
    _reply(0, const Reply(Status.missing));
  }
}

Future<JSUint8Array?> _load(String url) async {
  final response = await _worker
      .fetch(url.toJS, web.RequestInit(mode: 'same-origin', redirect: 'error'))
      .toDart;
  return readVerifiedModule(
    response,
    _worker.crypto.subtle,
    size: _size,
    digest: _digest,
  );
}
