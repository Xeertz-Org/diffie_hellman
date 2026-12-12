@TestOn('vm && !windows')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  final binary = Platform.environment['OPENSSL'] ?? 'openssl';
  String? skip;
  try {
    final version = Process.runSync(binary, ['version']);
    if (!RegExp(
      r'^OpenSSL (?:[3-9]|[1-9]\d+)\.',
    ).hasMatch(version.stdout.toString())) {
      skip = 'Requires OpenSSL 3 or later';
    }
  } on ProcessException {
    skip = 'OpenSSL is unavailable';
  }
  if (skip != null && Platform.environment.containsKey('OPENSSL')) {
    throw StateError(
      'The selected OPENSSL executable must provide OpenSSL 3 or later',
    );
  }

  Future<Uint8List> run(List<String> args, [List<int> input = const []]) async {
    final process = await Process.start(binary, args);
    final stdout = process.stdout.fold<BytesBuilder>(
      BytesBuilder(),
      (builder, chunk) => builder..add(chunk),
    );
    final stderr = process.stderr.drain<void>();
    process.stdin.add(input);
    await process.stdin.close();
    final bytes = (await stdout).takeBytes();
    await stderr;
    final status = await process.exitCode;
    if (status != 0) {
      throw StateError('OpenSSL ${args.first} exited with $status');
    }
    return bytes;
  }

  for (final (algorithm, encoding) in [
    ('DH', DhKeyEncoding.pkcs3),
    ('DHX', DhKeyEncoding.x942),
  ]) {
    test(
      '$algorithm ffdhe3072 agrees with OpenSSL in both directions',
      () async {
        final privatePem = await run([
          'genpkey',
          '-algorithm',
          algorithm,
          '-pkeyopt',
          'group:ffdhe3072',
        ]);
        final publicPem = await run(['pkey', '-pubout'], privatePem);
        final public = DhPublicKey.fromPem(ascii.decode(publicPem));
        expect(public.parameter.l, isNull);
        final remote = DhPkcs3Engine.fromKeyPair(
          DhKeyPair(
            privateKey: DhPrivateKey.fromPem(ascii.decode(privatePem)),
            publicKey: public,
          ),
        );
        final local = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072)
          ..generateKeyPair();
        final expected = local.computeSharedSecretBytes(public);
        expect(expected, hasLength(384));
        expect(
          base64Encode(remote.computeSharedSecretBytes(local.publicKey!)) ==
              base64Encode(expected),
          isTrue,
        );
        final dir = await Directory.systemTemp.createTemp('dh-interop-');
        addTearDown(() => dir.delete(recursive: true));
        final peer = File('${dir.path}/peer.pem');
        for (final (priv, pub) in [
          (
            privatePem,
            ascii.encode(local.publicKey!.toPem(encoding: encoding)),
          ),
          (
            ascii.encode(local.privateKey!.toPem(encoding: encoding)),
            publicPem,
          ),
        ]) {
          await peer.writeAsBytes(pub);
          final actual = await run([
            'pkeyutl',
            '-derive',
            '-inkey',
            '/dev/stdin',
            '-peerkey',
            peer.path,
            '-pkeyopt',
            'pad:1',
          ], priv);
          expect(base64Encode(actual) == base64Encode(expected), isTrue);
        }
      },
      skip: skip,
    );
  }
}
