@TestOn('vm || browser')
library;

import 'dart:collection';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import 'fixtures/ecdh_vectors.dart';
import 'fixtures/native_host.dart'
    if (dart.library.js_interop) 'fixtures/browser_host.dart';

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
        expect(await alice.deriveSharedSecret(peer), hex(vector.secret));
        expect(
          await bob.deriveSharedSecret(alice.publicKey),
          hex(vector.secret),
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
        final raw = alice.deriveSharedSecret(peer);
        final pending = Future.wait([
          for (final length in [1, 32, 8160])
            alice.deriveKey(peer, salt: [], length: length),
        ]);
        expect(alice.isDisposed, isFalse);
        final closing = alice.dispose();
        expect(alice.isDisposed, isTrue);
        await expectLater(alice.deriveSharedSecret(peer), throwsStateError);
        expect(await raw, hex(vector.secret));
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
          open(Uint8List(curve.privateKeyLength - 1)),
          throwsArgumentError,
        );
        final alice = await open(hex(vector.alice));
        final other = vectors.firstWhere((v) => v.curve != curve);
        final wrongCurve = EcdhPublicKey.fromBytes(
          hex(other.bobPublic),
          curve: other.curve,
        );
        final zero = EcdhPublicKey.fromBytes(
          Uint8List(curve.publicKeyLength)
            ..first = curve == EcdhCurve.p256 ? 4 : 0,
          curve: curve,
        );
        for (final invalid in [wrongCurve, zero]) {
          await expectLater(
            alice.deriveSharedSecret(invalid),
            throwsArgumentError,
          );
        }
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
        final maximum = curve.maxInfoLength;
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

      if (curve == EcdhCurve.p256) {
        test('preserves a valid point’s zero x-coordinate', () async {
          // OpenSSL pkey -pubcheck: uncompressed representation of 02 || 0^32.
          final point = EcdhPublicKey.fromBytes([
            4,
            ...Uint8List(32),
            ...hex(
              '66485c780e2f83d72433bd5d84a06bb6541c2af31dae871728bf856a174f93f4',
            ),
          ], curve: curve);
          final one = await open(Uint8List(32)..last = 1);
          expect(await one.deriveSharedSecret(point), Uint8List(32));
        });

        test('accepts 1 and n−1 but rejects zero and scalars ≥ n', () async {
          final order = hex(
            'ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551',
          );
          for (final invalid in [
            Uint8List(32),
            order,
            Uint8List.fromList(order)..last += 1,
            Uint8List.fromList(List.filled(32, 255)),
          ]) {
            await expectLater(open(invalid), throwsArgumentError);
          }
          final one = await open(Uint8List(32)..last = 1);
          final maximum = await open(Uint8List.fromList(order)..last -= 1);
          for (final key in [one, maximum]) {
            expect(
              await key.deriveSharedSecret(peer),
              peer.bytes.sublist(1, 33),
            );
          }
          expect(one.publicKey, isNot(maximum.publicKey));
        });
      }

      test('a stored private key reopens the same identity', () async {
        final stored = curve.generatePrivateKeyBytes();
        final first = await open(stored);
        final remote = await EcdhSession.generate(curve, webAssets: assets);
        addTearDown(remote.dispose);
        final expected = await remote.deriveKey(first.publicKey, salt: [1]);
        await first.dispose();

        final again = await open(stored);
        expect(again.publicKey, first.publicKey);
        expect(await again.deriveKey(remote.publicKey, salt: [1]), expected);
        expect(
          await again.deriveKey(remote.publicKey, salt: [2]),
          isNot(expected),
        );
        if (!_web) {
          final engine = EcdhEngine.fromPrivateKeyBytes(stored, curve: curve);
          addTearDown(engine.dispose);
          expect(engine.publicKey, first.publicKey);
        }
        final other = await open(curve.generatePrivateKeyBytes());
        expect(other.publicKey, isNot(first.publicKey));
      });
    });
  }
}
