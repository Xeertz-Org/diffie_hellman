@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:diffie_hellman/src/session/protocol.dart';
import 'package:diffie_hellman/src/session/web_protocol.dart';
import 'package:test/test.dart';

void main() {
  test('web messages can carry read-only public keys in both directions', () {
    for (final curve in EcdhCurve.values) {
      final raw = Uint8List(curve.publicKeyLength)..first = 4;
      final key = EcdhPublicKey.fromBytes(raw, curve: curve);
      final request = WebRequest.encode(
        1,
        Request(Operation.derive, publicKey: key.bytes),
      );
      final reply = WebReply.encode(
        1,
        Reply(Status.ok, bytes: key.bytes, handle: 1),
      );
      for (final message in [request.publicKey!, reply.bytes!]) {
        expect(message.isA<JSUint8Array>(), isTrue);
        final bytes = message.toDart;
        expect(bytes, raw);
        bytes.first = 0;
        expect(key.bytes, raw);
      }
    }
  });
}
