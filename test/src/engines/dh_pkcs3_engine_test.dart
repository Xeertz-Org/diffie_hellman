// ignore_for_file: deprecated_member_use_from_same_package

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:test/fake.dart';
import 'package:test/test.dart';

class _CountingEngine extends Fake implements DhPkcs3Engine {
  final DhPkcs3Engine delegate;
  int agreements = 0;

  _CountingEngine(this.delegate);

  @override
  Uint8List computeSharedSecretBytes(DhPublicKey otherPublicKey) {
    agreements++;
    return delegate.computeSharedSecretBytes(otherPublicKey);
  }
}

BigInt findSmallOrderElement(DhParameter parameter, int order) {
  for (BigInt base = BigInt.two; base < BigInt.from(100); base += BigInt.one) {
    BigInt candidate = base.modPow(
      (parameter.p - BigInt.one) ~/ BigInt.from(order),
      parameter.p,
    );
    if (candidate > BigInt.one &&
        candidate < parameter.p - BigInt.one &&
        candidate.modPow(BigInt.from(order), parameter.p) == BigInt.one) {
      return candidate;
    }
  }
  throw StateError('No small-order element found');
}

void main() {
  group('Test constructors', () {
    test('fromKeyPair', () {
      final parameter = DhGroup.ffdhe3072.parameter;
      final generated = DhPkcs3Engine.fromGroup(
        DhGroup.ffdhe3072,
      ).generateKeyPair();
      final keyPair = DhKeyPair(
        privateKey: DhPrivateKey.fromPem(generated.privateKey.toPem()),
        publicKey: DhPublicKey.fromPem(
          generated.publicKey.toPem(encoding: DhKeyEncoding.x942),
        ),
      );
      DhPkcs3Engine engine = DhPkcs3Engine.fromKeyPair(keyPair);

      expect(engine.parameter, parameter);
      expect(engine.keyPair, keyPair);
      expect(engine.publicKey, keyPair.publicKey);
      expect(engine.privateKey, keyPair.privateKey);
      expect(engine.secretKey, isNull);
    });
    test(
      'import checks both halves and never includes the private value in errors',
      () {
        final pair = DhPkcs3Engine.fromGroup(
          DhGroup.ffdhe2048,
        ).generateKeyPair();
        final p = pair.parameter;

        for (final (x, y) in [
          (BigInt.zero, pair.publicKey.value),
          (BigInt.one, pair.publicKey.value),
          (p.q!, pair.publicKey.value),
          (pair.privateKey.value, p.p - pair.publicKey.value),
          (BigInt.two, p.g.modPow(BigInt.two, p.p)),
        ]) {
          final input = DhKeyPair(
            publicKey: DhPublicKey(y, parameter: p),
            privateKey: DhPrivateKey(x, parameter: p),
          );
          expect(
            () => DhPkcs3Engine.fromKeyPair(input),
            throwsA(
              isA<ArgumentError>().having(
                (e) => e.invalidValue,
                'invalidValue',
                isNull,
              ),
            ),
          );
        }
      },
    );

    test('legacy RFC 5114 length applies to the imported key only', () {
      final group = DhGroup.g23.parameter;
      final domain = group.copyWith(l: group.q!.bitLength);
      final x = group.q! - BigInt.two;
      final pair = DhKeyPair(
        privateKey: DhPrivateKey(x, parameter: domain),
        publicKey: DhPublicKey(domain.g.modPow(x, domain.p), parameter: group),
      );
      final engine = DhPkcs3Engine.fromKeyPair(pair);
      expect(engine.keyPair, same(pair));
      expect(engine.generateKeyPair().parameter.l, isNull);
    });

    test('fromGroup', () {
      DhParameter parameterSpec = DhGroup.g14.parameter;
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);

      expect(engine.parameter, parameterSpec);
      expect(engine.keyPair, isNull);
      expect(engine.publicKey, isNull);
      expect(engine.privateKey, isNull);
      expect(engine.secretKey, isNull);
    });
  });

  test('Test computeSecretKey - no keyPair', () {
    DhParameter parameterSpec = DhGroup.g18.parameter;
    DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g18);

    expect(
      () => engine.computeSecretKey(BigInt.zero),
      throwsA(isA<StateError>()),
    );

    expect(engine.parameter, parameterSpec);
    expect(engine.keyPair, isNull);
    expect(engine.keyPair?.parameter, isNull);
    expect(engine.publicKey, isNull);
    expect(engine.privateKey, isNull);
    expect(engine.secretKey, isNull);
  });

  test('Test generateKeyPair', () {
    DhParameter parameter = DhGroup.g18.parameter;
    DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g18);

    DhKeyPair keyPair = engine.generateKeyPair();

    expect(engine.parameter, parameter);
    expect(engine.keyPair, keyPair);
    expect(engine.keyPair?.parameter, parameter);
    expect(engine.publicKey, isNotNull);
    expect(engine.privateKey, isNotNull);
    expect(
      engine.publicKey!.value,
      allOf(greaterThan(BigInt.one), lessThan(parameter.p - BigInt.one)),
    );
    expect(engine.privateKey!.value.bitLength, DhGroup.g18.parameter.l);
    expect(engine.secretKey, isNull);
  });

  test('Test generateKeyPair uses FFDHE short exponent size', () {
    DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.ffdhe2048);

    engine.generateKeyPair();

    expect(engine.privateKey!.value.bitLength, DhGroup.ffdhe2048.parameter.l);
    expect(engine.parameter.q, (engine.parameter.p - BigInt.one) ~/ BigInt.two);
  });

  group('deriveDirectionalKeys', () {
    const salt = [0, 255];
    const forward = [1];
    const reverse = [1, 0];
    final alice = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);
    final bob = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);

    setUp(() {
      alice.generateKeyPair();
      bob.generateKeyPair();
    });

    test('each call makes one agreement and uses the current pair', () {
      final local = _CountingEngine(alice);
      final peer = bob.publicKey!;
      for (int call = 1; call <= 2; call++) {
        if (call == 2) alice.generateKeyPair();
        final keys = local.deriveDirectionalKeys(
          peer,
          salt: salt,
          sendInfo: forward,
          receiveInfo: reverse,
        );
        expect(local.agreements, call);
        expect(keys.send, alice.deriveKey(peer, salt: salt, info: forward));
        expect(keys.receive, alice.deriveKey(peer, salt: salt, info: reverse));
      }
    });

    test('swapping the labels on the other peer swaps the two keys', () {
      alice.computeSecretKey(bob.publicKey!.value);
      final a = alice.deriveDirectionalKeys(
        bob.publicKey!,
        salt: salt,
        sendInfo: forward,
        receiveInfo: reverse,
      );
      expect(alice.secretKey, isNull);
      final b = bob.deriveDirectionalKeys(
        alice.publicKey!,
        salt: Uint8List.fromList(salt),
        sendInfo: Uint8List.fromList(reverse),
        receiveInfo: Uint8List.fromList(forward),
      );
      expect(a.send, hasLength(32));
      expect(a.receive, hasLength(32));
      expect(a.send, isNot(equals(a.receive)));
      expect(a.send, b.receive);
      expect(a.receive, b.send);
      expect(a.toString(), 'DhDirectionalKeys');
    });

    test('rejects invalid labels, salt and lengths and clears old secrets', () {
      final peer = bob.publicKey!;
      for (final (name, s, send, receive, length) in [
        ('sendInfo', salt, <int>[], reverse, 32),
        ('receiveInfo', salt, forward, <int>[], 32),
        ('receiveInfo', salt, forward, Uint8List.fromList(forward), 32),
        for (final n in [-1, 256]) ...[
          ('salt', [n], forward, reverse, 32),
          ('sendInfo', salt, [n], reverse, 32),
          ('receiveInfo', salt, forward, [n], 32),
        ],
        for (final length in [0, 8161])
          ('length', salt, forward, reverse, length),
      ]) {
        alice.computeSecretKey(peer.value);
        expect(
          () => alice.deriveDirectionalKeys(
            peer,
            salt: s,
            sendInfo: send,
            receiveInfo: receive,
            length: length,
          ),
          throwsA(
            isA<ArgumentError>().having((e) => e.name, 'parameter', name),
          ),
        );
        expect(alice.secretKey, isNull);
      }
    });

    test('requires a local pair and validates the peer on every call', () {
      final peer = bob.publicKey!;
      void derive(DhPkcs3Engine local, DhPublicKey other) {
        local.deriveDirectionalKeys(
          other,
          salt: salt,
          sendInfo: forward,
          receiveInfo: reverse,
        );
      }

      final empty = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072);
      expect(() => derive(empty, peer), throwsStateError);
      derive(alice, peer);
      final domain = peer.parameter;
      for (final invalid in [
        DhPublicKey(peer.value, parameter: DhGroup.ffdhe2048.parameter),
        DhPublicKey(BigInt.one, parameter: domain),
        DhPublicKey(domain.p - peer.value, parameter: domain),
      ]) {
        alice.computeSecretKey(peer.value);
        expect(() => derive(alice, invalid), throwsArgumentError);
        expect(alice.secretKey, isNull);
      }
    });
  });

  group('Test computeSecretKey', () {
    test('wrong setup', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);
      DhPkcs3Engine otherEngine = DhPkcs3Engine.fromGroup(DhGroup.g15);

      DhKeyPair otherKeyPair = otherEngine.generateKeyPair();
      engine.generateKeyPair();

      expect(
        () => engine.computeSharedSecretBytes(otherKeyPair.publicKey),
        throwsA(isA<ArgumentError>()),
      );
    });
    test('success', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g18);
      DhPkcs3Engine otherEngine = DhPkcs3Engine.fromGroup(DhGroup.g18);

      DhKeyPair keyPair = engine.generateKeyPair();
      DhKeyPair otherKeyPair = otherEngine.generateKeyPair();
      Uint8List secretKey = engine.computeSharedSecretBytes(
        otherKeyPair.publicKey,
      );
      Uint8List otherSecretKey = otherEngine.computeSharedSecretBytes(
        keyPair.publicKey,
      );
      expect(secretKey, otherSecretKey);
      expect(engine.secretKey, isNull);
      expect(secretKey.length, (keyPair.parameter.p.bitLength + 7) >> 3);
    });

    test('legacy raw API validates and stores secret', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);
      DhPkcs3Engine otherEngine = DhPkcs3Engine.fromGroup(DhGroup.g14);

      engine.generateKeyPair();
      DhKeyPair otherKeyPair = otherEngine.generateKeyPair();

      BigInt secretKey = engine.computeSecretKey(otherKeyPair.publicKey.value);

      expect(secretKey, engine.secretKey);
    });

    test('invalid public values are rejected', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);
      engine.generateKeyPair();
      DhParameter parameter = engine.parameter;

      for (BigInt value in [
        BigInt.zero,
        BigInt.one,
        parameter.p - BigInt.one,
        parameter.p,
        parameter.p + BigInt.one,
      ]) {
        expect(
          () => engine.computeSharedSecretBytes(
            DhPublicKey(value, parameter: parameter),
          ),
          throwsA(isA<ArgumentError>()),
        );
      }
    });

    test('small subgroup values are rejected', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g24);
      engine.generateKeyPair();
      DhParameter parameter = engine.parameter;
      BigInt smallOrderElement = findSmallOrderElement(parameter, 7);

      expect(
        () => engine.computeSharedSecretBytes(
          DhPublicKey(smallOrderElement, parameter: parameter),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(parameter.q, BigInt.parse(g24Q, radix: 16));
    });

    test('secret is cleared after regenerating keys', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);
      DhPkcs3Engine otherEngine = DhPkcs3Engine.fromGroup(DhGroup.g14);

      engine.generateKeyPair();
      DhKeyPair otherKeyPair = otherEngine.generateKeyPair();
      engine.computeSecretKey(otherKeyPair.publicKey.value);
      expect(engine.secretKey, isNotNull);

      engine.generateKeyPair();

      expect(engine.secretKey, isNull);
    });

    test('HKDF uses the fixed-width secret and truncates its last block', () {
      final named = DhGroup.ffdhe2048.parameter;
      final parameter = named.copyWith(clearL: true);
      final x = (parameter.q! + BigInt.one) >> 1;
      final pair = DhKeyPair(
        privateKey: DhPrivateKey(x, parameter: parameter),
        publicKey: DhPublicKey(
          parameter.g.modPow(x, parameter.p),
          parameter: parameter,
        ),
      );
      final engine = DhPkcs3Engine.fromKeyPair(pair);
      final peer = DhPublicKey(BigInt.from(4), parameter: parameter);
      expect(engine.computeSharedSecretBytes(peer), [
        ...List.filled(255, 0),
        2,
      ]);

      // Independent Python hmac result for 255 zero bytes followed by 0x02.
      final key = engine.deriveKey(
        peer,
        salt: List.filled(65, 255),
        info: [0, 255],
        length: 65,
      );
      expect(
        sha256.convert(key).toString(),
        'c0b4b5c62613665fd39deff73d1ba2ad2af0e16e71e77276455a08e18c7fda1f',
      );
    });

    test(
      'modern calls and failed operations discard a previous raw secret',
      () {
        final engine = DhPkcs3Engine.fromGroup(DhGroup.ffdhe2048)
          ..generateKeyPair();
        final peer = DhPkcs3Engine.fromGroup(
          DhGroup.ffdhe2048,
        ).generateKeyPair().publicKey;
        final other = DhPublicKey(
          peer.value,
          parameter: DhGroup.ffdhe3072.parameter,
        );
        for (final operation in <void Function()>[
          () => engine.computeSharedSecretBytes(peer),
          () => engine.deriveKey(peer, salt: []),
          () => expect(
            () => engine.computeSecretKey(BigInt.one),
            throwsArgumentError,
          ),
          () => expect(
            () => engine.computeSharedSecretBytes(other),
            throwsArgumentError,
          ),
          for (final length in [0, 8161])
            () => expect(
              () => engine.deriveKey(peer, salt: [], length: length),
              throwsArgumentError,
            ),
        ]) {
          engine.computeSecretKey(peer.value);
          expect(engine.secretKey, isNotNull);
          operation();
          expect(engine.secretKey, isNull);
        }
      },
    );

    test('named safe-prime checks agree with the subgroup equation', () {
      final engine = DhPkcs3Engine.fromGroup(DhGroup.ffdhe2048)
        ..generateKeyPair();
      final domain = engine.parameter;
      for (final y in [
        BigInt.two,
        BigInt.from(3),
        BigInt.from(17),
        engine.publicKey!.value,
        domain.p - engine.publicKey!.value,
        domain.p - BigInt.two,
      ]) {
        final peer = DhPublicKey(
          y,
          parameter: domain.copyWith(clearQ: true, clearL: true),
        );
        if (y.modPow(domain.q!, domain.p) == BigInt.one) {
          expect(engine.computeSharedSecretBytes(peer), hasLength(256));
        } else {
          expect(
            () => engine.computeSharedSecretBytes(peer),
            throwsArgumentError,
          );
        }
      }
    });

    test('deriveKey requires byte values in salt and info', () {
      final local = DhPkcs3Engine.fromGroup(DhGroup.ffdhe2048)
        ..generateKeyPair();
      final peer = DhPkcs3Engine.fromGroup(
        DhGroup.ffdhe2048,
      ).generateKeyPair().publicKey;
      const bytes = [0, 255];
      final typed = Uint8List.fromList(bytes);
      expect(
        local.deriveKey(peer, salt: bytes, info: bytes),
        local.deriveKey(peer, salt: typed, info: typed),
      );
      for (final n in [-1, 256]) {
        final invalid = [0, n, 255];
        for (final (name, salt, info) in [
          ('salt', invalid, bytes),
          ('info', bytes, invalid),
        ]) {
          local.computeSecretKey(peer.value);
          expect(
            () {
              local.deriveKey(peer, salt: salt, info: info);
            },
            throwsA(
              isA<ArgumentError>()
                  .having((e) => e.name, 'parameter', name)
                  .having((e) => e.invalidValue, 'input', isNull)
                  .having(
                    (e) => e.toString(),
                    'message',
                    isNot(contains('$n')),
                  ),
            ),
          );
          expect(local.secretKey, isNull);
        }
      }
    });

    test('deriveKey agrees on both parties', () {
      DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(DhGroup.g14);
      DhPkcs3Engine otherEngine = DhPkcs3Engine.fromGroup(DhGroup.g14);

      DhKeyPair keyPair = engine.generateKeyPair();
      DhKeyPair otherKeyPair = otherEngine.generateKeyPair();
      Uint8List salt = Uint8List.fromList(utf8.encode('test salt'));

      Uint8List key = engine.deriveKey(
        otherKeyPair.publicKey,
        salt: salt,
        info: utf8.encode('test context'),
      );
      Uint8List otherKey = otherEngine.deriveKey(
        keyPair.publicKey,
        salt: salt,
        info: utf8.encode('test context'),
      );

      expect(key, otherKey);
      expect(key.length, 32);
    });
  });
}
