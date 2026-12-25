import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

/// Saves a long-lived identity once, then reopens it for a new exchange.
Future<void> main() async {
  // Stands in for protected storage. A real app must never use plain files.
  final storage = <String, String>{};
  await _create(storage, EcdhCurve.x25519);

  final local = await _open(storage);
  try {
    final peer = await EcdhSession.generate(local.curve);
    try {
      await _agree(local, peer);
    } finally {
      await peer.dispose();
    }
  } finally {
    await local.dispose();
  }
}

/// Runs once. Peers learn the public key through an authenticated channel.
Future<void> _create(Map<String, String> storage, EcdhCurve curve) async {
  final secret = curve.generatePrivateKeyBytes();
  try {
    final session = await EcdhSession.fromPrivateKeyBytes(secret, curve: curve);
    try {
      storage['private'] = base64Encode(secret);
      storage['public'] = session.publicKey.toPem();
    } finally {
      await session.dispose();
    }
  } finally {
    secret.fillRange(0, secret.length, 0);
  }
}

/// Runs at every launch. The session is new but the key pair is the same.
Future<EcdhSession> _open(Map<String, String> storage) async {
  final expected = EcdhPublicKey.fromPem(storage['public']!);
  final secret = base64Decode(storage['private']!);
  try {
    final session = await EcdhSession.fromPrivateKeyBytes(
      secret,
      curve: expected.curve,
    );
    if (session.publicKey != expected) {
      await session.dispose();
      throw StateError('The stored keys do not match');
    }
    return session;
  } finally {
    secret.fillRange(0, secret.length, 0);
  }
}

/// Reusing a pair requires a fresh salt for every conversation.
Future<void> _agree(EcdhSession local, EcdhSession peer) async {
  final random = Random.secure();
  final salt = Uint8List.fromList(
    List.generate(32, (_) => random.nextInt(256)),
  );
  final info = utf8.encode('example/v1/session');
  final ours = await local.deriveKey(peer.publicKey, salt: salt, info: info);
  final theirs = await peer.deriveKey(local.publicKey, salt: salt, info: info);
  final matches = base64Encode(ours) == base64Encode(theirs);
  ours.fillRange(0, ours.length, 0);
  theirs.fillRange(0, theirs.length, 0);
  if (!matches) throw StateError('The peers derived different keys');
  print('Reopened the same identity and agreed on a new key.');
}
