import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

void main() {
  final random = Random.secure();
  // Share the same fresh, public salt with the other party.
  final salt = Uint8List.fromList(
    List.generate(32, (_) => random.nextInt(256)),
  );
  final request = utf8.encode('example/v1/client-to-server');
  final response = utf8.encode('example/v1/server-to-client');

  const curve = EcdhCurve.x25519;
  final client = EcdhEngine.generate(curve);
  try {
    final server = EcdhEngine.generate(curve);
    try {
      // Here the peers are in the same process. Across a network, authenticate
      // the public keys and session context before trusting them.
      final clientKeys = client.deriveDirectionalKeys(
        server.publicKey,
        salt: salt,
        sendInfo: request,
        receiveInfo: response,
      );
      final serverKeys = server.deriveDirectionalKeys(
        client.publicKey,
        salt: salt,
        sendInfo: response,
        receiveInfo: request,
      );
      // Compare only for this local demonstration. Never send or log keys.
      if (!_match(clientKeys.send, serverKeys.receive) ||
          !_match(clientKeys.receive, serverKeys.send)) {
        throw StateError('Peers derived different keys.');
      }
      print('Both peers agreed on two 32-byte keys.');
    } finally {
      server.dispose();
    }
  } finally {
    client.dispose();
  }
}

bool _match(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  var difference = 0;
  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }
  return difference == 0;
}
