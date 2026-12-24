import 'dart:io';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

void main(List<String> args) {
  final dir = Directory(args.single);
  File file(String name) => File('${dir.path}/$name');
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
    ).writeAsBytesSync(bob.deriveKey(pair.publicKey, salt: [1, 2]));
    return;
  }
  final engine = DhPkcs3Engine.fromKeyPair(
    DhKeyPair(
      privateKey: DhPrivateKey.fromPem(file('private.pem').readAsStringSync()),
      publicKey: DhPublicKey.fromPem(file('public.pem').readAsStringSync()),
    ),
  );
  final peer = DhPublicKey.fromPem(file('peer.pem').readAsStringSync());
  final Uint8List actual = engine.deriveKey(peer, salt: [1, 2]);
  final expected = file('expected').readAsBytesSync();
  if (actual.length != expected.length ||
      actual.indexed.any((v) => v.$2 != expected[v.$1])) {
    throw StateError('Incompatible key encoding or derivation');
  }
}
