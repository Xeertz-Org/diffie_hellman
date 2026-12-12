import 'dart:convert';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

void main() {
  DhPkcs3Engine dhEngine = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);
  DhPkcs3Engine otherDhEngine = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);

  DhKeyPair keyPair = dhEngine.generateKeyPair();
  DhKeyPair otherKeyPair = otherDhEngine.generateKeyPair();

  Uint8List salt = Uint8List.fromList(utf8.encode('example-session-salt'));
  Uint8List key = dhEngine.deriveKey(
    otherKeyPair.publicKey,
    salt: salt,
    info: utf8.encode('example context'),
  );
  Uint8List otherKey = otherDhEngine.deriveKey(
    keyPair.publicKey,
    salt: salt,
    info: utf8.encode('example context'),
  );

  print('Public key PEM:\n${keyPair.publicKey.toPem()}');
  print('Other public key PEM:\n${otherKeyPair.publicKey.toPem()}');
  print('Derived keys match: ${base64Encode(key) == base64Encode(otherKey)}');
}
