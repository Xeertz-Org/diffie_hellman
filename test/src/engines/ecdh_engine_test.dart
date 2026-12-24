import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

// A structurally valid PBES2 envelope with zeroed salt, IV and ciphertext.
// There is no private key or password in this fixture.
const _envelope = '''-----BEGIN ENCRYPTED PRIVATE KEY-----
MIGkMGAGCSqGSIb3DQEFDTBTMDIGCSqGSIb3DQEFDDAlBBAAAAAAAAAAAAAAAAAA
AAAAAgMJJ8AwDAYIKoZIhvcNAgkFADAdBglghkgBZQMEASoEEAAAAAAAAAAAAAAA
AAAAAAAEQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
-----END ENCRYPTED PRIVATE KEY-----
''';

void main() {
  test('reads and writes encrypted envelopes without the native asset', () {
    final key = EcdhEncryptedPrivateKey.fromPem(_envelope);
    final der = key.toDer();
    final restored = EcdhEncryptedPrivateKey.fromDer(der);
    der.fillRange(0, der.length, 0);
    expect(key.toPem(), _envelope);
    expect(restored.toPem(), _envelope);
  });

  test('reports unavailability without loading another crypto library', () {
    expect(EcdhEngine.isAvailable, isFalse);
    for (final curve in EcdhCurve.values) {
      expect(EcdhEngine.supports(curve), isFalse, reason: curve.algorithm);
    }
  });

  test('resolves both Flutter files against the deployment base', () {
    final assets = EcdhWebAssets.flutter(
      (key) =>
          'assets/${key.replaceFirst('runtime.', 'runtime.123.').replaceFirst('crypto.', 'crypto.456.')}',
      base: Uri.parse('https://example.org/app/'),
    );
    const root =
        'https://example.org/app/assets/packages/diffie_hellman_native/assets';
    expect(assets.worker, Uri.parse('$root/runtime.123.mjs'));
    expect(assets.module, Uri.parse('$root/crypto.456.wasm'));
    expect(() => EcdhWebAssets.fromBase(Uri.parse(root)), throwsArgumentError);
  });

  for (final curve in EcdhCurve.values) {
    test('${curve.algorithm} sessions require explicit support', () async {
      expect(await EcdhSession.supports(curve), isFalse);
      final bytes = Uint8List(curve.keyLength);
      for (final open in <Future<EcdhSession> Function()>[
        () => EcdhSession.generate(curve),
        () => EcdhSession.fromPrivateKeyBytes(bytes, curve: curve),
        () => EcdhSession.fromEncryptedPrivateKey(
          EcdhEncryptedPrivateKey.fromPem(_envelope),
          password: Uint8List(32),
          expectedPublicKey: EcdhPublicKey.fromBytes(bytes, curve: curve),
        ),
      ]) {
        await expectLater(open(), throwsUnsupportedError);
      }
    });

    test('${curve.algorithm} constructors require the native asset', () {
      final bytes = Uint8List(curve.keyLength);
      final public = EcdhPublicKey.fromBytes(bytes, curve: curve);
      final backup = EcdhEncryptedPrivateKey.fromPem(_envelope);
      for (final create in <EcdhEngine Function()>[
        () => EcdhEngine.generate(curve),
        () => EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve),
        () => EcdhEngine.fromEncryptedPrivateKey(
          backup,
          password: Uint8List(32),
          expectedPublicKey: public,
        ),
        if (curve == EcdhCurve.x25519) ...[
          X25519Engine.generate,
          () => X25519Engine.fromPrivateKeyBytes(bytes),
        ] else ...[
          X448Engine.generate,
          () => X448Engine.fromPrivateKeyBytes(bytes),
        ],
      ]) {
        expect(
          create,
          throwsA(
            isA<UnsupportedError>().having(
              (error) => error.message,
              'message',
              contains(curve.algorithm),
            ),
          ),
        );
      }
    });
  }
}
