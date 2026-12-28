@TestOn('vm')
library;

import 'dart:collection';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import 'fixtures/native_host.dart';

void main() {
  if (!nativeHostSupported) {
    test('unsupported hosts keep native key agreement disabled', () {
      expect(EcdhEngine.isAvailable, isFalse);
      for (final curve in EcdhCurve.values) {
        expect(EcdhEngine.supports(curve), isFalse);
        expect(() => EcdhEngine.generate(curve), throwsUnsupportedError);
      }
    });
    return;
  }

  test('the native asset advertises every curve before key generation', () {
    expect(EcdhEngine.isAvailable, isTrue);
    for (final curve in EcdhCurve.values) {
      expect(EcdhEngine.supports(curve), isTrue, reason: curve.algorithm);
    }
  });

  for (final curve in EcdhCurve.values) {
    group(curve.algorithm, () {
      late EcdhEngine alice, bob;
      late EcdhPublicKey peer;

      setUp(() {
        alice = EcdhEngine.generate(curve);
        addTearDown(alice.dispose);
        bob = EcdhEngine.generate(curve);
        addTearDown(bob.dispose);
        peer = bob.publicKey;
      });

      test('fresh pairs agree and outputs are independent', () {
        expect(alice.curve, curve);
        expect(alice.publicKey, isNot(peer));
        expect(peer.curve, curve);
        expect(peer.bytes, hasLength(curve.publicKeyLength));
        final secret = alice.deriveSharedSecret(peer);
        expect(secret, hasLength(curve.sharedSecretLength));
        expect(secret, bob.deriveSharedSecret(alice.publicKey));
        final salt = [0, 7, 255];
        final outgoing = alice.deriveDirectionalKeys(
          peer,
          salt: salt,
          sendInfo: [4],
          receiveInfo: [4, 0],
        );
        final key = bob.deriveKey(alice.publicKey, salt: salt, info: [4]);
        expect(key, hasLength(32));
        expect(outgoing.send, key);
        expect(outgoing.receive, isNot(key));
        expect(outgoing.toString(), 'EcdhDirectionalKeys');
        outgoing.send.fillRange(0, 32, 0);
        expect(alice.deriveKey(peer, salt: salt, info: [4]), key);
        expect(alice.deriveKey(peer, salt: [7], info: [4]), isNot(key));
        expect(salt, [0, 7, 255]);
      });

      test('rejects unusable peers and can continue with a valid one', () {
        for (final first in curve == EcdhCurve.p256 ? [4] : [0, 1]) {
          final bytes = Uint8List(curve.publicKeyLength)..first = first;
          final invalid = EcdhPublicKey.fromBytes(bytes, curve: curve);
          expect(() => alice.deriveSharedSecret(invalid), throwsArgumentError);
          expect(() => alice.deriveKey(invalid, salt: []), throwsArgumentError);
          expect(
            () => alice.deriveDirectionalKeys(
              invalid,
              salt: [],
              sendInfo: [1],
              receiveInfo: [2],
            ),
            throwsArgumentError,
          );
        }
        expect(
          alice.deriveKey(peer, salt: []),
          bob.deriveKey(alice.publicKey, salt: []),
        );
      });

      test('rejects a public key from a different curve', () {
        final other = EcdhCurve.values.firstWhere((value) => value != curve);
        final key = EcdhEngine.generate(other);
        addTearDown(key.dispose);
        expect(
          () => alice.deriveSharedSecret(key.publicKey),
          throwsArgumentError,
        );
        expect(
          () => alice.deriveKey(key.publicKey, salt: []),
          throwsArgumentError,
        );
        expect(
          () => alice.deriveDirectionalKeys(
            key.publicKey,
            salt: [],
            sendInfo: [1],
            receiveInfo: [2],
          ),
          throwsArgumentError,
        );
      });

      test('enforces the bounds per direction and per HKDF context', () {
        for (final length in [-1, 0, 8161]) {
          expect(
            () => alice.deriveKey(peer, salt: [], length: length),
            throwsRangeError,
          );
          expect(
            () => alice.deriveDirectionalKeys(
              peer,
              salt: [],
              sendInfo: [1],
              receiveInfo: [2],
              length: length,
            ),
            throwsRangeError,
          );
        }
        final maximum = switch (curve) {
          EcdhCurve.x25519 => 960,
          EcdhCurve.x448 => 912,
          EcdhCurve.p256 => 894,
        };
        final send = Uint8List(maximum);
        final receive = Uint8List(maximum)..last = 1;
        for (final length in [1, 8160]) {
          final pair = alice.deriveDirectionalKeys(
            peer,
            salt: [],
            sendInfo: send,
            receiveInfo: receive,
            length: length,
          );
          for (final (label, key) in [
            (send, pair.send),
            (receive, pair.receive),
          ]) {
            expect(key, hasLength(length));
            expect(
              key,
              bob.deriveKey(
                alice.publicKey,
                salt: [],
                info: label,
                length: length,
              ),
            );
          }
        }
        final tooLong = Uint8List(maximum + 1);
        expect(
          () => alice.deriveKey(peer, salt: [], info: tooLong),
          throwsArgumentError,
        );
        for (final (outgoing, incoming) in [
          (send, tooLong),
          (tooLong, receive),
        ]) {
          expect(
            () => alice.deriveDirectionalKeys(
              peer,
              salt: [],
              sendInfo: outgoing,
              receiveInfo: incoming,
            ),
            throwsArgumentError,
          );
        }
      });

      test('rejects empty or identical labels including distinct lists', () {
        for (final (send, receive) in <(List<int>, List<int>)>[
          ([], [1]),
          ([1], []),
          ([7, 9], Uint8List.fromList([7, 9])),
        ]) {
          expect(
            () => alice.deriveDirectionalKeys(
              peer,
              salt: [],
              sendInfo: send,
              receiveInfo: receive,
            ),
            throwsArgumentError,
          );
        }
      });

      test('rejects invalid bytes without printing private inputs', () {
        for (final invalid in [-1, 256]) {
          final bytes = List.filled(curve.privateKeyLength, 74)..last = invalid;
          expect(
            () => EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve),
            throwsA(
              isA<ArgumentError>()
                  .having((error) => error.invalidValue, 'invalidValue', isNull)
                  .having(
                    (error) => error.toString(),
                    'description',
                    isNot(contains(bytes.toString())),
                  ),
            ),
          );
          expect(
            () => alice.deriveKey(peer, salt: [invalid]),
            throwsArgumentError,
          );
          expect(
            () => alice.deriveKey(peer, salt: [], info: [invalid]),
            throwsArgumentError,
          );
          for (final (salt, send, receive) in [
            ([invalid], [1], [2]),
            ([7], [invalid], [2]),
            ([7], [1], [invalid]),
          ]) {
            expect(
              () => alice.deriveDirectionalKeys(
                peer,
                salt: salt,
                sendInfo: send,
                receiveInfo: receive,
              ),
              throwsArgumentError,
            );
          }
        }
        for (final size in [
          curve.privateKeyLength - 1,
          curve.privateKeyLength + 1,
        ]) {
          expect(
            () => EcdhEngine.fromPrivateKeyBytes(Uint8List(size), curve: curve),
            throwsArgumentError,
          );
        }
      });

      test('allows repeated disposal and keeps only the public key usable', () {
        final public = alice.publicKey;
        expect(alice.isDisposed, isFalse);
        alice.dispose();
        alice.dispose();
        expect(alice.isDisposed, isTrue);
        expect(alice.curve, curve);
        expect(alice.publicKey, public);
        expect(() => alice.deriveSharedSecret(peer), throwsStateError);
        expect(() => alice.deriveKey(peer, salt: []), throwsStateError);
        expect(
          () => alice.deriveDirectionalKeys(
            peer,
            salt: [],
            sendInfo: [1],
            receiveInfo: [2],
          ),
          throwsStateError,
        );
      });

      test('checks lifetime after reading an input that disposes the key', () {
        expect(
          () => alice.deriveKey(peer, salt: _CallbackList(alice.dispose)),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'reason',
              contains('disposed'),
            ),
          ),
        );
        expect(alice.isDisposed, isTrue);
      });

      test(
        'isolates can share public values but not native key handles',
        () async {
          final port = ReceivePort();
          addTearDown(port.close);
          expect(() => port.sendPort.send(alice), throwsArgumentError);
          port.sendPort.send(alice.publicKey);
          expect(await port.first, alice.publicKey);
        },
      );
    });
  }
}

final class _CallbackList extends ListBase<int> {
  final void Function() onRead;

  _CallbackList(this.onRead);

  @override
  int get length => 1;

  @override
  set length(int value) => throw UnsupportedError('read only');

  @override
  int operator [](int index) {
    onRead();
    return 7;
  }

  @override
  void operator []=(int index, int value) =>
      throw UnsupportedError('read only');
}
