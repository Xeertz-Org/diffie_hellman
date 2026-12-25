import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  test('creates distinct private keys without the native asset', () {
    for (final curve in EcdhCurve.values) {
      final key = curve.generatePrivateKeyBytes();
      expect(key, hasLength(curve == EcdhCurve.x25519 ? 32 : 56));
      expect(key.toSet().length, greaterThan(8), reason: 'every byte varies');
      expect(curve.generatePrivateKeyBytes(), isNot(key));
    }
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
      ]) {
        await expectLater(open(), throwsUnsupportedError);
      }
    });

    test('${curve.algorithm} constructors require the native asset', () {
      final bytes = Uint8List(curve.keyLength);
      for (final create in <EcdhEngine Function()>[
        () => EcdhEngine.generate(curve),
        () => EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve),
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
