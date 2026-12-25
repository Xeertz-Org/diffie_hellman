import 'package:diffie_hellman/diffie_hellman.dart';

void check(List<int> a, List<int> b) {
  if (a.isEmpty ||
      a.length != b.length ||
      a.indexed.any((v) => b[v.$1] != v.$2)) {
    throw StateError('The two peers did not agree');
  }
}

Future<Map<String, String>> run({DhWebAssets? dh, EcdhWebAssets? ec}) async {
  final results = <String, String>{};
  const group = DhGroup.ffdhe2048;
  final alice = DhPkcs3Engine.fromGroup(group);
  final pair = alice.generateKeyPair();
  // Open each saved key again, as an app does at the next launch.
  final saved = DhKeyPair(
    publicKey: DhPublicKey.fromPem(pair.publicKey.toPem()),
    privateKey: DhPrivateKey.fromPem(pair.privateKey.toPem()),
  );
  final bob = await DhSession.generate(group, webAssets: dh);
  try {
    final reopened = await DhSession.fromKeyPair(saved, webAssets: dh);
    try {
      final expected = await bob.deriveKey(pair.publicKey, salt: [1]);
      check(alice.deriveKey(bob.publicKey, salt: [1]), expected);
      check(await reopened.deriveKey(bob.publicKey, salt: [1]), expected);
      results['modularWorker'] = 'ok';
    } finally {
      await reopened.dispose();
    }
  } finally {
    await bob.dispose();
  }
  for (final curve in EcdhCurve.values) {
    final secret = curve.generatePrivateKeyBytes();
    final peer = await EcdhSession.generate(curve, webAssets: ec);
    try {
      List<int>? identity;
      for (var launch = 0; launch < 2; launch++) {
        final local = await EcdhSession.fromPrivateKeyBytes(
          secret,
          curve: curve,
          webAssets: ec,
        );
        try {
          check(identity ??= local.publicKey.bytes, local.publicKey.bytes);
          check(
            await local.deriveKey(peer.publicKey, salt: [2]),
            await peer.deriveKey(local.publicKey, salt: [2]),
          );
        } finally {
          await local.dispose();
        }
      }
      results[curve.algorithm] = 'ok';
    } finally {
      await peer.dispose();
    }
  }
  return {...results, 'result': 'ok'};
}
