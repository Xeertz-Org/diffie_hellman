@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

import '../fixtures/native_host.dart';
import '../fixtures/rfc7748.dart';

void main() {
  if (!nativeHostSupported) return;

  final binary = Platform.environment['OPENSSL'] ?? 'openssl';
  String? skip;
  try {
    final version = Process.runSync(binary, ['version']);
    if (!RegExp(r'^OpenSSL (?:[3-9]|[1-9]\d+)\.')
        .hasMatch('${version.stdout}')) {
      skip = 'Requires OpenSSL 3 or later';
    }
  } on ProcessException {
    skip = 'OpenSSL is unavailable';
  }
  if (skip != null && Platform.environment.containsKey('OPENSSL')) {
    throw StateError('The selected OPENSSL must provide OpenSSL 3 or later');
  }

  Future<Uint8List> run(
    List<String> args,
    List<int> input, {
    String? password,
  }) async {
    final process = await Process.start(
      binary,
      args,
      environment: password == null ? null : {'TEST_PASSWORD': password},
    );
    final bytes = process.stdout.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    final errors = process.stderr.drain<void>();
    process.stdin.add(input);
    await process.stdin.close();
    final output = (await bytes).takeBytes();
    await errors;
    final status = await process.exitCode;
    if (status != 0) {
      throw StateError('OpenSSL ${args.first} exited with $status');
    }
    return output;
  }

  final random = Random.secure();
  String password() =>
      base64UrlEncode(List.generate(32, (_) => random.nextInt(256)));

  Future<Uint8List> protect(Uint8List der, String password) => run(
    [
      'pkcs8',
      '-topk8',
      '-inform',
      'DER',
      '-outform',
      'DER',
      '-v2',
      'aes-256-cbc',
      '-v2prf',
      'hmacWithSHA256',
      '-iter',
      '1000000',
      '-passout',
      'env:TEST_PASSWORD',
    ],
    der,
    password: password,
  );

  test('rejects Ed25519 even when the expected public bytes match', () async {
    // Encode the published 32-byte example as an Ed25519 seed.
    final seed = hex('302e020100300506032b657004220420${vectors.first.bob}');
    final der = await run([
      'pkey',
      '-inform',
      'DER',
      '-pubout',
      '-outform',
      'DER',
    ], seed);
    final expected = EcdhPublicKey.fromBytes(
      der.sublist(der.length - EcdhCurve.x25519.keyLength),
      curve: EcdhCurve.x25519,
    );
    final pass = password();
    final backup = EcdhEncryptedPrivateKey.fromDer(await protect(seed, pass));
    expect(
      () => EcdhEngine.fromEncryptedPrivateKey(
        backup,
        expectedPublicKey: expected,
        password: ascii.encode(pass),
      ),
      throwsFormatException,
    );
  }, skip: skip);

  for (final vector in vectors) {
    final curve = vector.curve;
    // PKCS#8 wrapping of Bob's published RFC 7748 example.
    final prefix = curve == EcdhCurve.x25519
        ? '302e020100300506032b656e04220420'
        : '3046020100300506032b656f043a0438';
    final bob = hex('$prefix${vector.bob}');

    test(
      '${curve.algorithm} re-encrypts an OpenSSL PKCS#8 key for OpenSSL',
      () async {
        final original = password();
        final encrypted = await protect(bob, original);
        final expected = EcdhPublicKey.fromBytes(
          hex(vector.bobPublic),
          curve: curve,
        );
        final key = EcdhEngine.fromEncryptedPrivateKey(
          EcdhEncryptedPrivateKey.fromDer(encrypted),
          expectedPublicKey: expected,
          password: ascii.encode(original),
          exportable: true,
        );
        addTearDown(key.dispose);
        final replacement = password();
        final backup = key.exportEncryptedPrivateKey(
          password: ascii.encode(replacement),
        );
        final public = await run(
          [
            'pkey',
            '-passin',
            'env:TEST_PASSWORD',
            '-pubout',
            '-outform',
            'DER',
          ],
          ascii.encode(backup.toPem()),
          password: replacement,
        );
        expect(public, expected.toDer());
      },
      skip: skip,
    );

    test(
      '${curve.algorithm} exchanges public keys and agrees with OpenSSL',
      () async {
        final alice = EcdhEngine.fromPrivateKeyBytes(
          hex(vector.alice),
          curve: curve,
        );
        addTearDown(alice.dispose);
        final dir = await Directory.systemTemp.createTemp('ecdh_test_');
        addTearDown(() => dir.delete(recursive: true));
        final file = File.fromUri(dir.uri.resolve('alice.pem'));
        await file.writeAsString(alice.publicKey.toPem());
        final parsed = await run([
          'pkey',
          '-pubin',
          '-in',
          file.path,
          '-outform',
          'DER',
        ], const []);
        expect(parsed, alice.publicKey.toDer());

        final publicPem = await run(['pkey', '-inform', 'DER', '-pubout'], bob);
        final peer = EcdhPublicKey.fromPem(ascii.decode(publicPem));
        expect(peer.bytes, hex(vector.bobPublic));
        expect(peer.toPem(), ascii.decode(publicPem).replaceAll('\r\n', '\n'));

        // pkeyutl requires a file on Windows. This is a public test vector.
        final example = File.fromUri(dir.uri.resolve('bob.der'));
        await example.writeAsBytes(bob);
        final shared = await run([
          'pkeyutl',
          '-derive',
          '-keyform',
          'DER',
          '-inkey',
          example.path,
          '-peerkey',
          file.path,
        ], const []);
        // These command arguments contain published test data only.
        final publicKeys = [vector.alicePublic, vector.bobPublic]..sort();
        final expected = await run([
          'kdf',
          '-binary',
          '-keylen',
          '48',
          '-digest',
          'SHA256',
          '-kdfopt',
          'hexkey:${_hex(shared)}',
          '-kdfopt',
          'hexsalt:ee00ff',
          '-kdfopt',
          'hexinfo:${publicKeys.join()}00a5',
          'HKDF',
        ], const []);
        expect(
          alice.deriveKey(
            peer,
            salt: [238, 0, 255],
            info: [0, 165],
            length: 48,
          ),
          expected,
        );
      },
      skip: skip,
    );
  }
}

String _hex(List<int> input) =>
    input.map((value) => value.toRadixString(16).padLeft(2, '0')).join();
