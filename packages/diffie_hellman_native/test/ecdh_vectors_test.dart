@TestOn('vm')
library;

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import 'fixtures/ecdh_vectors.dart';
import 'fixtures/native_host.dart';

void main() {
  if (!nativeHostSupported) return;

  final salt = hex('000102030405060708090a0b0c');
  final request = hex('f0f1f2f3f4f5f6f7f8f9');
  final reply = hex('00ff');

  for (final vector in vectors) {
    final curve = vector.curve;
    final rfc = curve == EcdhCurve.p256 ? 8291 : 7748;
    group('RFC $rfc ${curve.algorithm}', () {
      test('imports both private keys and derives each direction', () {
        final bytes = hex(vector.alice);
        final alice = EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve);
        addTearDown(alice.dispose);
        expect(alice.curve, curve);
        expect(bytes, hex(vector.alice));
        bytes.fillRange(0, bytes.length, 0);
        final bob = EcdhEngine.fromPrivateKeyBytes(
          hex(vector.bob).toList(),
          curve: curve,
        );
        addTearDown(bob.dispose);
        expect(alice.publicKey.bytes, hex(vector.alicePublic));
        expect(bob.publicKey.bytes, hex(vector.bobPublic));
        final secret = alice.deriveSharedSecret(bob.publicKey);
        expect(secret, hex(vector.secret));
        secret.fillRange(0, secret.length, 0);
        expect(bob.deriveSharedSecret(alice.publicKey), hex(vector.secret));

        final outgoing = alice.deriveDirectionalKeys(
          bob.publicKey,
          salt: salt,
          sendInfo: request,
          receiveInfo: reply,
          length: 42,
        );
        expect(outgoing.send, hex(vector.forward));
        expect(outgoing.receive, hex(vector.backward));

        final incoming = bob.deriveDirectionalKeys(
          alice.publicKey,
          salt: salt,
          sendInfo: reply,
          receiveInfo: request,
          length: 42,
        );
        expect(incoming.receive, outgoing.send);
        expect(incoming.send, outgoing.receive);
        for (final (label, expected) in [
          (request, outgoing.send),
          (reply, outgoing.receive),
        ]) {
          expect(
            bob.deriveKey(alice.publicKey, salt: salt, info: label, length: 42),
            expected,
          );
        }
      });

      test('the curve selects the matching engine type', () {
        final bytes = hex(vector.alice);
        final (named, isNamed) = switch (curve) {
          EcdhCurve.x25519 => (
            X25519Engine.fromPrivateKeyBytes(bytes),
            isA<X25519Engine>(),
          ),
          EcdhCurve.x448 => (
            X448Engine.fromPrivateKeyBytes(bytes),
            isA<X448Engine>(),
          ),
          EcdhCurve.p256 => (
            P256Engine.fromPrivateKeyBytes(bytes),
            isA<P256Engine>(),
          ),
        };
        addTearDown(named.dispose);
        expect(named.publicKey.bytes, hex(vector.alicePublic));
        for (final engine in [
          EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve),
          EcdhEngine.generate(curve),
        ]) {
          addTearDown(engine.dispose);
          expect(engine, isNamed);
        }
      });

      test('empty salt and info, and the first and last HKDF blocks', () {
        final alice = EcdhEngine.fromPrivateKeyBytes(
          hex(vector.alice),
          curve: curve,
        );
        addTearDown(alice.dispose);
        final bob = EcdhEngine.fromPrivateKeyBytes(
          hex(vector.bob),
          curve: curve,
        );
        addTearDown(bob.dispose);
        final expected = hex(vector.empty);
        expect(alice.deriveKey(bob.publicKey, salt: []), expected);
        expect(alice.deriveKey(bob.publicKey, salt: [], length: 1), [
          expected.first,
        ]);
        final maximum = alice.deriveKey(bob.publicKey, salt: [], length: 8160);
        expect(maximum, hasLength(8160));
        expect(maximum.take(32), expected);
        expect(maximum.skip(8160 - 32), hex(vector.lastBlock));
      });
    });
  }
}
