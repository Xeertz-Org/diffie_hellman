import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

/// Both peers are local for this example. In a network protocol, authenticate
/// the public keys and agree on the group, roles and fresh salt first.
Future<void> main() async {
  final files = const bool.fromEnvironment('dart.library.js_interop')
      ? DhWebAssets.fromBase(Uri.base.resolve('dh/'))
      : null;
  const group = DhGroup.ffdhe3072;
  final alice = await DhSession.generate(group, webAssets: files);
  DhSession? bob;
  DhDirectionalKeys? a;
  DhDirectionalKeys? b;
  try {
    bob = await DhSession.generate(group, webAssets: files);
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    a = await derive(alice, bob.publicKey, salt, initiator: true);
    b = await derive(bob, alice.publicKey, salt, initiator: false);
    if (!_same(a.send, b.receive) || !_same(b.send, a.receive)) {
      throw StateError('The peers derived different keys.');
    }
  } finally {
    for (final keys in [a, b].nonNulls) {
      keys.send.fillRange(0, keys.send.length, 0);
      keys.receive.fillRange(0, keys.receive.length, 0);
    }
    await bob?.dispose();
    await alice.dispose();
  }
}

/// Works with either DhSession or EcdhSession, retaining its result type.
Future<K> derive<P extends Object, K extends DirectionalKeys>(
  KeyAgreementSession<P, K> session,
  P authenticatedPeer,
  Uint8List salt, {
  required bool initiator,
}) {
  final forward = utf8.encode('example/v1/initiator-to-responder');
  final reverse = utf8.encode('example/v1/responder-to-initiator');
  return session.deriveDirectionalKeys(
    authenticatedPeer,
    salt: salt,
    sendInfo: initiator ? forward : reverse,
    receiveInfo: initiator ? reverse : forward,
  );
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}
