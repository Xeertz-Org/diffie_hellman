import 'dart:io';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

void main(List<String> args) {
  final dir = Directory(args.single);
  File file(String name) => File('${dir.path}/$name');
  const salt = [1, 2];
  const outbound = [3];
  const inbound = [4];
  if (!file('public.pem').existsSync()) {
    final alice = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);
    final pair = alice.generateKeyPair();
    final bob = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);
    final peer = bob.generateKeyPair();
    file('public.pem').writeAsStringSync(pair.publicKey.toPem());
    file('private.pem').writeAsStringSync(pair.privateKey.toPem());
    file('peer.pem').writeAsStringSync(peer.publicKey.toPem());
    file(
      'expected',
    ).writeAsBytesSync(bob.deriveKey(pair.publicKey, salt: salt));
    file('send').writeAsBytesSync(
      bob.deriveKey(pair.publicKey, salt: salt, info: outbound),
    );
    file('receive').writeAsBytesSync(
      bob.deriveKey(pair.publicKey, salt: salt, info: inbound),
    );
    return;
  }
  final engine = DhPkcs3Engine.fromKeyPair(
    DhKeyPair(
      privateKey: DhPrivateKey.fromPem(file('private.pem').readAsStringSync()),
      publicKey: DhPublicKey.fromPem(file('public.pem').readAsStringSync()),
    ),
  );
  final peer = DhPublicKey.fromPem(file('peer.pem').readAsStringSync());
  void check(String name, Uint8List actual) {
    final expected = file(name).readAsBytesSync();
    if (actual.length != expected.length ||
        actual.indexed.any((v) => v.$2 != expected[v.$1])) {
      throw StateError('Incompatible key encoding or derivation for $name');
    }
  }

  check('expected', engine.deriveKey(peer, salt: salt));
  final DhDirectionalKeys keys = engine.deriveDirectionalKeys(
    peer,
    salt: salt,
    sendInfo: outbound,
    receiveInfo: inbound,
  );
  check('send', keys.send);
  check('receive', keys.receive);
}
