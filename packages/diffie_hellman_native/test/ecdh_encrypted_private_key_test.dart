@TestOn('vm')
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import 'fixtures/native_host.dart';
import 'fixtures/rfc7748.dart';

void main() {
  if (!nativeHostSupported) return;

  final random = Random.secure();
  // Start with a zero byte to check that OpenSSL gets the full length.
  Uint8List password([int length = 32]) {
    final bytes = Uint8List(length);
    for (var i = 1; i < length; i++) {
      bytes[i] = random.nextInt(256);
    }
    return bytes;
  }

  for (final vector in vectors) {
    final curve = vector.curve;
    group(curve.algorithm, () {
      test('keeps new and imported keys non-exportable by default', () {
        for (final key in [
          EcdhEngine.generate(curve),
          EcdhEngine.fromPrivateKeyBytes(hex(vector.alice), curve: curve),
          if (curve == EcdhCurve.x25519) ...[
            X25519Engine.generate(),
            X25519Engine.fromPrivateKeyBytes(hex(vector.alice)),
          ] else ...[
            X448Engine.generate(),
            X448Engine.fromPrivateKeyBytes(hex(vector.alice)),
          ],
        ]) {
          addTearDown(key.dispose);
          expect(key.isExportable, isFalse);
          expect(
            () => key.exportEncryptedPrivateKey(password: password()),
            throwsStateError,
          );
        }
      });

      test('reopens the same identity from DER and PEM after disposal', () {
        final local = EcdhEngine.generate(curve, exportable: true);
        addTearDown(local.dispose);
        final peer = EcdhPublicKey.fromBytes(
          hex(vector.bobPublic),
          curve: curve,
        );
        final expected = local.deriveKey(peer, salt: [1]);
        final secret = password();
        final backup = local.exportEncryptedPrivateKey(password: secret);
        final other = local.exportEncryptedPrivateKey(password: secret);
        // Check the salt and initialization vector independently.
        final der = backup.toDer();
        final second = other.toDer();
        expect(der.sublist(35, 51), isNot(second.sublist(35, 51)));
        expect(der.sublist(85, 101), isNot(second.sublist(85, 101)));
        expect(local.isExportable, isTrue);
        local.dispose();
        expect(local.isExportable, isFalse);
        expect(
          () => local.exportEncryptedPrivateKey(password: secret),
          throwsStateError,
        );
        final stored = EcdhEncryptedPrivateKey.fromDer(der);
        final explicitLength = EcdhEncryptedPrivateKey.fromDer(
          _withKeyLength(der, 32),
        );
        der.fillRange(0, der.length, 0);
        expect(stored.toDer(), backup.toDer());
        expect(stored.toString(), 'EcdhEncryptedPrivateKey');
        final pem = other.toPem().replaceAll('\n', '\r\n');
        for (final saved in [
          stored,
          explicitLength,
          EcdhEncryptedPrivateKey.fromPem(pem),
        ]) {
          final restored = EcdhEngine.fromEncryptedPrivateKey(
            saved,
            password: secret,
            expectedPublicKey: local.publicKey,
          );
          addTearDown(restored.dispose);
          expect(restored.publicKey, local.publicKey);
          expect(restored.isExportable, isFalse);
          expect(restored.deriveKey(peer, salt: [1]), expected);
          expect(
            () => restored.exportEncryptedPrivateKey(password: secret),
            throwsStateError,
          );
        }
      });

      test('rejects a wrong password or a different local identity', () {
        final secret = password();
        final local = EcdhEngine.fromPrivateKeyBytes(
          hex(vector.alice),
          curve: curve,
          exportable: true,
        );
        addTearDown(local.dispose);
        final key = local.exportEncryptedPrivateKey(password: secret);
        final wrongPeer = EcdhPublicKey.fromBytes(
          hex(vector.bobPublic),
          curve: curve,
        );
        for (final (pass, public) in [
          (Uint8List.fromList(secret)..last ^= 1, local.publicKey),
          (secret, wrongPeer),
        ]) {
          expect(
            () => EcdhEngine.fromEncryptedPrivateKey(
              key,
              password: pass,
              expectedPublicKey: public,
            ),
            throwsA(
              isA<FormatException>()
                  .having((e) => e.source, 'source', isNull)
                  .having(
                    (e) => e.toString(),
                    'message',
                    isNot(
                      anyOf(contains(pass.toString()), contains(key.toPem())),
                    ),
                  ),
            ),
          );
        }
        final restored = EcdhEngine.fromEncryptedPrivateKey(
          key,
          password: secret,
          expectedPublicKey: local.publicKey,
        );
        addTearDown(restored.dispose);
        expect(restored.publicKey.bytes, hex(vector.alicePublic));
      });

      test(
        'requires one encrypted PEM block and bounded PKCS#8 parameters',
        () {
          final bytes = hex(vector.alice);
          final key = switch (curve) {
            EcdhCurve.x25519 => X25519Engine.fromPrivateKeyBytes(
              bytes,
              exportable: true,
            ),
            EcdhCurve.x448 => X448Engine.fromPrivateKeyBytes(
              bytes,
              exportable: true,
            ),
          };
          addTearDown(key.dispose);
          expect(key.publicKey.bytes, hex(vector.alicePublic));
          final encrypted = key.exportEncryptedPrivateKey(password: password());
          final pem = encrypted.toPem();
          for (final invalid in [
            '$pem$pem',
            pem.replaceAll('ENCRYPTED PRIVATE KEY', 'PRIVATE KEY'),
            key.publicKey.toPem(),
          ]) {
            expect(
              () => EcdhEncryptedPrivateKey.fromPem(invalid),
              throwsA(
                isA<FormatException>().having(
                  (e) => e.source,
                  'source',
                  isNull,
                ),
              ),
            );
          }

          // DER positions in the OpenSSL PBES2 encoding with a 16-byte salt.
          final der = encrypted.toDer();
          expect(der[34], 16);
          expect(der.sublist(51, 56), hex('02030927c0')); // 600,000 iterations.
          // Keep every enclosing DER length correct when shortening a field.
          final shortSalt = Uint8List.fromList([
            ...der.take(35),
            ...der.skip(36),
          ]);
          for (final index in [2, 4, 17, 19, 32, 34]) {
            shortSalt[index]--;
          }
          expect(der[102], curve == EcdhCurve.x25519 ? 64 : 80);
          final removed = der[102] - 48; // Shorten to three AES blocks.
          final shortCiphertext = der.sublist(0, der.length - removed)
            ..[2] -= removed
            ..[102] -= removed;
          for (final invalid in [
            Uint8List(0),
            der.sublist(0, der.length - 1),
            Uint8List.fromList([...der, 0]),
            Uint8List(1024),
            encrypted.toDer()..[3] = 0x31, // SET instead of SEQUENCE.
            encrypted.toDer()..[4] = 0x80, // Indefinite length.
            encrypted.toDer()..[4] ^= 1, // PBES2 sequence length.
            encrypted
                .toDer() // Matched but incorrect PBES2 lengths.
              ..[4] -= 1
              ..[17] -= 1,
            encrypted.toDer()..[30] ^= 1, // Key derivation algorithm.
            encrypted.toDer()..[32] -= 1, // PBKDF2 parameter length.
            encrypted.toDer()..[33] = 0x03, // Salt must be an OCTET STRING.
            encrypted
                .toDer() // Matched but incorrect PBKDF2 lengths.
              ..[19] -= 1
              ..[32] -= 1,
            shortSalt,
            encrypted.toDer()..[55] -= 1, // 599,999 iterations.
            encrypted.toDer()..setAll(53, hex('0f4241')), // 1,000,001.
            _withKeyLength(der, 31),
            _withKeyLength(der, 33),
            encrypted.toDer()..[67] ^= 1, // PRF.
            encrypted.toDer()..[82] ^= 1, // Cipher.
            encrypted.toDer()..[84] = 0, // IV length.
            encrypted.toDer()..[101] = 0x03, // Ciphertext tag.
            shortCiphertext,
          ]) {
            expect(
              () => EcdhEncryptedPrivateKey.fromDer(invalid),
              throwsFormatException,
            );
          }
        },
      );
    });
  }

  test('accepts both password length limits without changing the input', () {
    final key = X448Engine.generate(exportable: true);
    addTearDown(key.dispose);
    for (final length in [1, 1024]) {
      final secret = password(length);
      final copy = Uint8List.fromList(secret);
      final backup = key.exportEncryptedPrivateKey(password: secret);
      expect(secret, copy);
      secret.fillRange(0, secret.length, 0);
      final restored = EcdhEngine.fromEncryptedPrivateKey(
        backup,
        password: copy,
        expectedPublicKey: key.publicKey,
      );
      addTearDown(restored.dispose);
      expect(restored, isA<X448Engine>());
      expect(restored.publicKey, key.publicKey);
    }
  });

  test('rejects invalid password sizes without exposing the input', () {
    final key = X25519Engine.generate(exportable: true);
    addTearDown(key.dispose);
    final backup = key.exportEncryptedPrivateKey(password: password());
    for (final length in [0, 1025]) {
      final invalid = Uint8List(length);
      final error = throwsA(
        isA<ArgumentError>().having(
          (e) => e.invalidValue,
          'invalidValue',
          isNull,
        ),
      );
      expect(() => key.exportEncryptedPrivateKey(password: invalid), error);
      expect(
        () => EcdhEngine.fromEncryptedPrivateKey(
          backup,
          password: invalid,
          expectedPublicKey: key.publicKey,
        ),
        error,
      );
    }
  });
}

// SunJCE includes the optional PBKDF2 keyLength after the iteration count.
Uint8List _withKeyLength(Uint8List der, int length) {
  final field = [0x02, 0x01, length];
  final encoded = Uint8List.fromList([
    ...der.take(56),
    ...field,
    ...der.skip(56),
  ]);
  for (final index in [2, 4, 17, 19, 32]) {
    encoded[index] += field.length;
  }
  return encoded;
}
