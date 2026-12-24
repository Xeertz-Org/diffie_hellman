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
  final bob = await DhSession.generate(group, webAssets: dh);
  try {
    check(
      alice.deriveKey(bob.publicKey, salt: [1]),
      await bob.deriveKey(pair.publicKey, salt: [1]),
    );
    results['modularWorker'] = 'ok';
  } finally {
    await bob.dispose();
  }
  for (final curve in EcdhCurve.values) {
    final first = await EcdhSession.generate(curve, webAssets: ec);
    try {
      final second = await EcdhSession.generate(curve, webAssets: ec);
      try {
        check(
          await first.deriveKey(second.publicKey, salt: [2]),
          await second.deriveKey(first.publicKey, salt: [2]),
        );
        results[curve.algorithm] = 'ok';
      } finally {
        await second.dispose();
      }
    } finally {
      await first.dispose();
    }
  }
  return {...results, 'result': 'ok'};
}
