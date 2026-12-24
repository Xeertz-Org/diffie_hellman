@TestOn('browser')
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  const curve = EcdhCurve.x25519;
  final base = Uri.base.resolve('packages/diffie_hellman_native/assets/');
  final files = EcdhWebAssets.fromBase(base);
  final faulty = EcdhWebAssets(
    worker: Uri.base.resolve('fixtures/faulty_worker.mjs'),
    module: files.module,
  );
  Future<EcdhSession> open(EcdhWebAssets assets) =>
      EcdhSession.generate(curve, webAssets: assets);

  Future<T> inZone<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    runZonedGuarded(() async {
      result.complete(await operation());
    }, result.completeError);
    return result.future;
  }

  test('checks both protocol version and family before opening', () async {
    for (final field in ['version', 'family']) {
      final mismatch = EcdhWebAssets(
        worker: faulty.worker.replace(queryParameters: {'mismatch': field}),
        module: files.module,
      );
      await expectLater(open(mismatch), throwsUnsupportedError);
    }
  });

  test(
    'a failed shared start reaches each caller in its own error zone',
    () async {
      final missing = EcdhWebAssets(
        worker: files.worker,
        module: base.resolve('unavailable.wasm'),
      );
      Future<bool> probe() =>
          inZone(() => EcdhSession.supports(curve, webAssets: missing));

      expect(await Future.wait([probe(), probe()]), [false, false]);
      expect(await probe(), isFalse);
    },
  );

  test('concurrent disposals finish even if the worker disconnects', () async {
    final a = await open(faulty);
    addTearDown(a.dispose);
    final b = await open(faulty);
    addTearDown(b.dispose);
    await Future.wait([inZone(a.dispose), inZone(a.dispose)]);
    expect(b.isDisposed, isTrue);
    await expectLater(b.deriveKey(a.publicKey, salt: []), throwsStateError);
  });

  test('truncated single or directional keys invalidate the worker', () async {
    for (final directional in [false, true]) {
      final a = await open(faulty);
      addTearDown(a.dispose);
      final b = await open(faulty);
      addTearDown(b.dispose);
      final derive = directional
          ? a.deriveDirectionalKeys(
              b.publicKey,
              salt: [],
              sendInfo: [1],
              receiveInfo: [2],
            )
          : a.deriveKey(b.publicKey, salt: []);
      await expectLater(derive, throwsStateError);
      expect(a.isDisposed, isTrue);
      expect(b.isDisposed, isTrue);
    }
  });

  test('a malformed exported backup invalidates the worker', () async {
    final key = await EcdhSession.generate(
      curve,
      webAssets: faulty,
      exportable: true,
    );
    addTearDown(key.dispose);
    await expectLater(
      key.exportEncryptedPrivateKey(password: Uint8List(32)),
      throwsStateError,
    );
    expect(key.isDisposed, isTrue);
  });

  test('rejects untrusted worker and module URLs before loading', () async {
    final other = base.replace(host: 'example.invalid');
    for (final unsafe in [
      other,
      base.replace(userInfo: 'untrusted'),
      Uri.parse('data:,unsupported'),
      Uri.parse('relative'),
    ]) {
      for (final assets in [
        EcdhWebAssets(worker: unsafe, module: files.module),
        EcdhWebAssets(worker: files.worker, module: unsafe),
      ]) {
        await expectLater(open(assets), throwsArgumentError);
      }
    }
  });

  test(
    'a broken module cannot borrow a healthy worker or disable it',
    () async {
      final active = await open(files);
      addTearDown(active.dispose);
      final missing = EcdhWebAssets(
        worker: files.worker,
        module: base.resolve('missing.wasm'),
      );
      final wrong = EcdhWebAssets(worker: files.worker, module: files.worker);
      await expectLater(open(missing), throwsUnsupportedError);
      await expectLater(open(wrong), throwsStateError);
      expect(await EcdhSession.supports(curve, webAssets: wrong), isFalse);
      final other = await open(files);
      addTearDown(other.dispose);
      expect(
        await active.deriveKey(other.publicKey, salt: []),
        await other.deriveKey(active.publicKey, salt: []),
      );
    },
  );
}
