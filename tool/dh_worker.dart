// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:js_interop';

import 'package:diffie_hellman/src/session/dh_dispatcher.dart';
import 'package:diffie_hellman/src/session/web_protocol.dart';
import 'package:web/web.dart' as web;

/// Standalone worker for finite-field agreement. No native package is needed.
void main() {
  final worker = globalContext as web.DedicatedWorkerGlobalScope;
  final dispatcher = DhDispatcher();
  worker.onmessage = (web.MessageEvent event) {
    if (event.data != null) throw StateError('Unexpected worker configuration');
    worker.onmessage = (web.MessageEvent event) {
      final request = event.data as WebRequest;
      dispatcher.dispatch(request.id, request.decode(), (id, reply) {
        worker.postMessage(WebReply.encode(id, reply));
      });
    }.toJS;
    worker.postMessage(WebReply.encode(0, dispatcher.ready()));
  }.toJS;
}
