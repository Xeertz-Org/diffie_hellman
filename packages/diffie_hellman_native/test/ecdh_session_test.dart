@TestOn('vm || browser')
library;

import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import 'fixtures/native_host.dart'
    if (dart.library.js_interop) 'fixtures/browser_host.dart';
import 'fixtures/rfc7748.dart';

const _web = bool.fromEnvironment('dart.library.js_interop');

void main() {
  // Resolve relative to the test server's private suite directory.
  final assets = _web
      ? EcdhWebAssets.fromBase(
          Uri.base.resolve('packages/diffie_hellman_native/assets/'),
        )
      : null;

  if (!_web && !nativeHostSupported) {
    test('an unavailable native engine cannot open a session', () async {
      for (final curve in EcdhCurve.values) {
        expect(await EcdhSession.supports(curve), isFalse);
        await expectLater(EcdhSession.generate(curve), throwsUnsupportedError);
      }
    });
    return;
  }

  test(
    'both families use the same typed API and close independently',
    () async {
      Future<K> derive<P extends Object, K extends DirectionalKeys>(
        KeyAgreementSession<P, K> session,
        P peer,
      ) => session.deriveDirectionalKeys(
        peer,
        salt: [1],
        sendInfo: [2],
        receiveInfo: [3],
      );

      const group = DhGroup.ffdhe2048;
      final files = _web
          ? DhWebAssets.fromBase(
              Uri.base.resolve('packages/diffie_hellman/assets/'),
            )
          : null;
      final dh = await DhSession.generate(group, webAssets: files);
      addTearDown(dh.dispose);
      final ec = await EcdhSession.generate(
        EcdhCurve.x25519,
        webAssets: assets,
      );
      addTearDown(ec.dispose);
      final remote = DhPkcs3Engine.fromGroup(group)..generateKeyPair();
      final vector = vectors.firstWhere((v) => v.curve == ec.curve);
      final peer = EcdhPublicKey.fromBytes(
        hex(vector.bobPublic),
        curve: ec.curve,
      );
      final DhDirectionalKeys modular = await derive(dh, remote.publicKey!);
      final EcdhDirectionalKeys elliptic = await derive(ec, peer);
      expect(
        modular.send,
        remote.deriveKey(dh.publicKey, salt: [1], info: [2]),
      );
      if (_web) {
        expect(
          await DhSession.supports(
            group,
            webAssets: DhWebAssets(worker: assets!.worker),
          ),
          isFalse,
        );
        expect(
          await EcdhSession.supports(
            ec.curve,
            webAssets: EcdhWebAssets(
              worker: files!.worker,
              module: assets.module,
            ),
          ),
          isFalse,
        );
      }
      await dh.dispose();
      expect(ec.isDisposed, isFalse);
      expect(elliptic.receive, await ec.deriveKey(peer, salt: [1], info: [3]));
    },
  );

  for (final vector in vectors) {
    final curve = vector.curve;
    final peer = EcdhPublicKey.fromBytes(hex(vector.bobPublic), curve: curve);

    Future<EcdhSession> open(List<int> key) async {
      final session = await EcdhSession.fromPrivateKeyBytes(
        key,
        curve: curve,
        webAssets: assets,
      );
      addTearDown(session.dispose);
      return session;
    }

    group('EcdhSession ${curve.algorithm}', () {
      test('concurrent imports retain their own keys and inputs', () async {
        expect(await EcdhSession.supports(curve, webAssets: assets), isTrue);
        final bytes = hex(vector.alice);
        final pending = Future.wait([
          open(bytes),
          open(hex(vector.bob).toList()),
        ]);
        bytes.fillRange(0, bytes.length, 0);
        final [alice, bob] = await pending;
        expect(alice.curve, curve);
        expect(alice.publicKey.bytes, hex(vector.alicePublic));
        expect(bob.publicKey, peer);
        expect(EcdhEngine.supports(curve), !_web);
        expect(alice.isExportable, isFalse);
        await expectLater(
          alice.exportEncryptedPrivateKey(password: Uint8List(1)),
          throwsStateError,
        );

        final salt = hex('000102030405060708090a0b0c');
        final request = hex('f0f1f2f3f4f5f6f7f8f9');
        final reply = hex('00ff');
        final outgoing = alice.deriveDirectionalKeys(
          bob.publicKey,
          salt: salt,
          sendInfo: request,
          receiveInfo: reply,
          length: 42,
        );
        final incoming = bob.deriveKey(
          alice.publicKey,
          salt: salt,
          info: request,
          length: 42,
        );
        for (final input in [salt, request, reply]) {
          input.fillRange(0, input.length, 0);
        }
        final pair = await outgoing;
        expect(pair.send, hex(vector.forward));
        expect(pair.receive, hex(vector.backward));
        expect(await incoming, pair.send);
        await alice.dispose();
        expect(
          await bob.deriveKey(alice.publicKey, salt: []),
          hex(vector.empty),
        );
      });

      test('closes after pending work and rejects new operations', () async {
        final alice = await open(hex(vector.alice));
        final expected = hex(vector.empty);
        final pending = Future.wait([
          for (final length in [1, 32, 8160])
            alice.deriveKey(peer, salt: [], length: length),
        ]);
        expect(alice.isDisposed, isFalse);
        final closing = alice.dispose();
        expect(alice.isDisposed, isTrue);
        await expectLater(alice.deriveKey(peer, salt: []), throwsStateError);
        final [one, whole, longest] = await pending;
        expect(one, [expected.first]);
        expect(whole, expected);
        expect(longest, hasLength(8160));
        expect(longest.take(32), expected);
        expect(longest.skip(8160 - 32), hex(vector.lastBlock));
        await closing;
        await alice.dispose();
        expect(alice.publicKey.bytes, hex(vector.alicePublic));
      });

      test('rechecks lifetime if an input closes the session', () async {
        final alice = await open(hex(vector.alice));
        late Future<void> closing;
        final salt = UnmodifiableListView(
          Iterable.generate(1, (_) {
            closing = alice.dispose();
            return 7;
          }),
        );
        await expectLater(alice.deriveKey(peer, salt: salt), throwsStateError);
        await closing;
        expect(alice.isDisposed, isTrue);
      });

      test('rejects invalid requests without disabling the session', () async {
        final invalid = hex(vector.alice).toList()..last = 256;
        await expectLater(
          open(invalid),
          throwsA(
            isA<ArgumentError>()
                .having((error) => error.invalidValue, 'invalidValue', isNull)
                .having(
                  (error) => error.toString(),
                  'message',
                  isNot(contains(invalid.toString())),
                ),
          ),
        );
        await expectLater(
          open(Uint8List(curve.keyLength - 1)),
          throwsArgumentError,
        );
        final alice = await open(hex(vector.alice));
        final other = vectors.singleWhere((v) => v.curve != curve);
        final wrongCurve = EcdhPublicKey.fromBytes(
          hex(other.bobPublic),
          curve: other.curve,
        );
        final zero = EcdhPublicKey.fromBytes(
          Uint8List(curve.keyLength),
          curve: curve,
        );
        for (final (key, length) in [
          (zero, 32),
          (wrongCurve, 32),
          (wrongCurve, 0),
        ]) {
          await expectLater(
            alice.deriveKey(key, salt: [], length: length),
            throwsA(
              isA<ArgumentError>().having(
                (e) => e.name,
                'name',
                'otherPublicKey',
              ),
            ),
          );
        }
        for (final length in [0, 8161]) {
          await expectLater(
            alice.deriveKey(peer, salt: [], length: length),
            throwsRangeError,
          );
        }
        final maximum = curve == EcdhCurve.x25519 ? 960 : 912;
        final label = Uint8List(maximum);
        expect(
          await alice.deriveKey(peer, salt: [], info: label),
          hasLength(32),
        );
        final tooLong = Uint8List(maximum + 1);
        for (final (send, receive) in <(List<int>, List<int>)>[
          ([], [1]),
          ([2], [2]),
          ([3], tooLong),
          ([-1], [4]),
        ]) {
          await expectLater(
            alice.deriveDirectionalKeys(
              peer,
              salt: [],
              sendInfo: send,
              receiveInfo: receive,
            ),
            throwsArgumentError,
          );
        }
        expect(await alice.deriveKey(peer, salt: []), hex(vector.empty));
      });

      test('checks the identity after the owner has closed', () async {
        final local = await EcdhSession.generate(
          curve,
          exportable: true,
          webAssets: assets,
        );
        addTearDown(local.dispose);
        expect(local.isExportable, isTrue);
        final public = local.publicKey;
        final remote = await EcdhSession.generate(curve, webAssets: assets);
        addTearDown(remote.dispose);
        expect(remote.isExportable, isFalse);
        await expectLater(
          remote.exportEncryptedPrivateKey(password: Uint8List(1)),
          throwsStateError,
        );
        final remoteKey = remote.publicKey;
        expect(public, isNot(remoteKey));
        final expected = await remote.deriveKey(public, salt: []);
        await remote.dispose();
        final secret = _password(32)..first = 0;
        final password = Uint8List.fromList(secret);
        final pending = local.exportEncryptedPrivateKey(password: password);
        password.fillRange(0, password.length, 255);
        final closing = local.dispose();
        expect(local.isExportable, isFalse);
        final backup = await pending;
        await closing;

        Future<EcdhSession> restore(
          Uint8List pass,
          EcdhPublicKey expectedKey,
        ) => EcdhSession.fromEncryptedPrivateKey(
          backup,
          password: pass,
          expectedPublicKey: expectedKey,
          webAssets: assets,
        );

        for (final (pass, identity) in [
          (Uint8List.fromList(secret)..last ^= 1, public),
          (secret, remoteKey),
        ]) {
          await expectLater(
            restore(pass, identity),
            throwsA(
              isA<FormatException>().having((e) => e.source, 'source', isNull),
            ),
          );
        }
        for (final length in [0, 1025]) {
          await expectLater(
            restore(Uint8List(length), public),
            throwsArgumentError,
          );
        }
        if (!_web) {
          final native = EcdhEngine.fromEncryptedPrivateKey(
            backup,
            password: secret,
            expectedPublicKey: public,
          );
          addTearDown(native.dispose);
          expect(native.deriveKey(remoteKey, salt: []), expected);
        }
        final reopening = restore(secret, public);
        secret.fillRange(0, secret.length, 0);
        final restored = await reopening;
        addTearDown(restored.dispose);
        expect(restored.publicKey, public);
        expect(restored.isExportable, isFalse);
        expect(await restored.deriveKey(remoteKey, salt: []), expected);
        await expectLater(
          restored.exportEncryptedPrivateKey(password: Uint8List(1)),
          throwsStateError,
        );
      });

      test(
        'explicit import and restore grants allow password rotation',
        () async {
          final imported = await EcdhSession.fromPrivateKeyBytes(
            hex(vector.alice),
            curve: curve,
            exportable: true,
            webAssets: assets,
          );
          addTearDown(imported.dispose);
          final public = imported.publicKey;
          for (final length in [0, 1025]) {
            await expectLater(
              imported.exportEncryptedPrivateKey(password: Uint8List(length)),
              throwsArgumentError,
            );
          }
          final first = _password(1);
          final backup = await imported.exportEncryptedPrivateKey(
            password: first,
          );
          await imported.dispose();
          final restored = await EcdhSession.fromEncryptedPrivateKey(
            backup,
            password: first,
            expectedPublicKey: public,
            exportable: true,
            webAssets: assets,
          );
          addTearDown(restored.dispose);
          final second = _password(1024);
          final updated = await restored.exportEncryptedPrivateKey(
            password: second,
          );
          await restored.dispose();
          final reopened = await EcdhSession.fromEncryptedPrivateKey(
            updated,
            password: second,
            expectedPublicKey: public,
            webAssets: assets,
          );
          addTearDown(reopened.dispose);
          expect(reopened.isExportable, isFalse);
          expect(await reopened.deriveKey(peer, salt: []), hex(vector.empty));
        },
      );
    });
  }
}

Uint8List _password(int length) {
  final random = Random.secure();
  return Uint8List.fromList(List.generate(length, (_) => random.nextInt(256)));
}
