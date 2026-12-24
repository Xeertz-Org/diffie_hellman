import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/session/protocol.dart';

// A public key exposes an unmodifiable Dart view. The development compiler
// requires a native typed array for JS interop. Copy only those public bytes.
JSUint8Array? _publicBytes(Uint8List? bytes) =>
    bytes == null ? null : Uint8List.fromList(bytes).toJS;

extension type WebDomain._(JSObject _) implements JSObject {
  external WebDomain({
    required JSUint8Array p,
    required JSUint8Array g,
    required JSUint8Array? q,
    required int? l,
  });

  factory WebDomain.encode(Domain domain) => WebDomain(
    p: domain.p.toJS,
    g: domain.g.toJS,
    q: domain.q?.toJS,
    l: domain.l,
  );

  external JSUint8Array get p;
  external JSUint8Array get g;
  external JSUint8Array? get q;
  external int? get l;

  Domain decode() => (p: p.toDart, g: g.toDart, q: q?.toDart, l: l);
}

/// Structured clone preserves typed arrays in both Dart web compilers.
/// Do not pass Dart objects or JavaScript-facing names from minified classes.
extension type WebRequest._(JSObject _) implements JSObject {
  external WebRequest({
    required int id,
    required int operation,
    required int handle,
    required int? curve,
    required WebDomain? domain,
    required bool exportable,
    required int length,
    JSUint8Array? publicKey,
    JSUint8Array? secret,
    JSUint8Array? backup,
    JSUint8Array? salt,
    JSUint8Array? info,
    JSUint8Array? secondInfo,
  });

  factory WebRequest.encode(int id, Request request) => WebRequest(
    id: id,
    operation: request.operation.index,
    handle: request.handle,
    curve: request.curve?.index,
    domain: request.domain == null ? null : WebDomain.encode(request.domain!),
    exportable: request.exportable,
    length: request.length,
    publicKey: _publicBytes(request.publicKey),
    secret: request.secret?.toJS,
    backup: request.backup?.toJS,
    salt: request.salt?.toJS,
    info: request.info?.toJS,
    secondInfo: request.secondInfo?.toJS,
  );

  external int get id;
  external int get operation;
  external int get handle;
  external int? get curve;
  external WebDomain? get domain;
  external bool get exportable;
  external int get length;
  external JSUint8Array? get publicKey;
  external JSUint8Array? get secret;
  external JSUint8Array? get backup;
  external JSUint8Array? get salt;
  external JSUint8Array? get info;
  external JSUint8Array? get secondInfo;

  Request decode() => Request(
    Operation.values[operation],
    handle: handle,
    domain: domain?.decode(),
    curve: curve == null ? null : EcdhCurve.values[curve!],
    exportable: exportable,
    length: length,
    publicKey: publicKey?.toDart,
    secret: secret?.toDart,
    backup: backup?.toDart,
    salt: salt?.toDart,
    info: info?.toDart,
    secondInfo: secondInfo?.toDart,
  );
}

extension type WebReply._(JSObject _) implements JSObject {
  external WebReply({
    required int id,
    required int status,
    required int handle,
    JSUint8Array? bytes,
    JSUint8Array? second,
  });

  factory WebReply.encode(int id, Reply reply) => WebReply(
    id: id,
    status: reply.status.index,
    handle: reply.handle,
    bytes: reply.handle == 0 ? reply.bytes?.toJS : _publicBytes(reply.bytes),
    second: reply.second?.toJS,
  );

  external int get id;
  external int get status;
  external int get handle;
  external JSUint8Array? get bytes;
  external JSUint8Array? get second;

  Reply decode() => Reply(
    Status.values[status],
    handle: handle,
    bytes: bytes?.toDart,
    second: second?.toDart,
  );
}
