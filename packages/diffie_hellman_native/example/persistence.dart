import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman/diffie_hellman.dart';

// Keep the password-based operations and both engines off the UI isolate.
Future<void> main() => Isolate.run(_roundTrip);

void _roundTrip() {
  // In an app, retrieve this secret from a separate protected store.
  final random = Random.secure();
  final password = Uint8List(32);
  final directory = Directory.systemTemp.createTempSync('ecdh_example_');
  try {
    for (var i = 0; i < password.length; i++) {
      password[i] = random.nextInt(256);
    }
    final file = File.fromUri(directory.uri.resolve('backup.der'));
    final EcdhPublicKey expected;
    final Digest trustedDigest;
    final int trustedLength;
    final local = EcdhEngine.generate(EcdhCurve.x25519, exportable: true);
    try {
      expected = local.publicKey;
      final der = local.exportEncryptedPrivateKey(password: password).toDer();
      trustedDigest = sha256.convert(der);
      trustedLength = der.length;
      file.writeAsBytesSync(der, flush: true);
    } finally {
      local.dispose();
    }

    // Keep the length, digest and public key in a separate trusted record.
    final Uint8List encrypted;
    final input = file.openSync();
    try {
      encrypted = input.readSync(trustedLength + 1);
    } finally {
      input.closeSync();
    }
    if (encrypted.length != trustedLength ||
        sha256.convert(encrypted) != trustedDigest) {
      throw StateError('The backup has changed');
    }
    final restored = EcdhEngine.fromEncryptedPrivateKey(
      EcdhEncryptedPrivateKey.fromDer(encrypted),
      password: password,
      expectedPublicKey: expected,
    );
    try {
      if (restored.publicKey != expected || restored.isExportable) {
        throw StateError('Unexpected restored key');
      }
      print('Restored the original key with export disabled.');
    } finally {
      restored.dispose();
    }
  } finally {
    password.fillRange(0, password.length, 0);
    directory.deleteSync(recursive: true);
  }
}
