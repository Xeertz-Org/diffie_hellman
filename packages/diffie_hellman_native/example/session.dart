import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Future<void> main() async {
  // For Dart web, serve the two package files next to the page in crypto/.
  final files = const bool.fromEnvironment('dart.library.js_interop')
      ? EcdhWebAssets.fromBase(Uri.base.resolve('crypto/'))
      : null;
  const curve = EcdhCurve.x448;
  final alice = await EcdhSession.generate(curve, webAssets: files);
  EcdhSession? bob;
  Uint8List? first;
  Uint8List? second;
  try {
    bob = await EcdhSession.generate(curve, webAssets: files);
    // Both peers are local here. Authenticate peer keys and session
    // parameters before using them in a network protocol.
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List.generate(32, (_) => random.nextInt(256)),
    );
    final info = utf8.encode('example/v1/session');
    first = await alice.deriveKey(bob.publicKey, salt: salt, info: info);
    second = await bob.deriveKey(alice.publicKey, salt: salt, info: info);
    var difference = first.length ^ second.length;
    for (var i = 0; i < min(first.length, second.length); i++) {
      difference |= first[i] ^ second[i];
    }
    if (difference != 0) throw StateError('Peers derived different keys.');
    print('Both peers agreed on a ${first.length}-byte key.');
  } finally {
    first?.fillRange(0, first.length, 0);
    second?.fillRange(0, second.length, 0);
    await alice.dispose();
    await bob?.dispose();
  }
}
