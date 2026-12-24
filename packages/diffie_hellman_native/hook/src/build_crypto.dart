import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'openssl_source.dart';
import 'openssl_target.dart';

const _options = [
  'no-shared',
  'no-pinshared',
  'no-tests',
  'no-apps',
  'no-docs',
  'no-makedepend',
  'no-dso',
  'no-autoload-config',
  'no-legacy',
  'no-err',
  'no-filenames',
  'no-cmp',
  'no-cms',
  'no-http',
  'no-ocsp',
  'no-ts',
  'no-ct',
  'no-dh',
  'no-dsa',
  'no-ec2m',
  'no-ml-dsa',
  'no-ml-kem',
  'no-slh-dsa',
  'no-sm2',
];

final _makeOptions = Platform.isWindows
    ? ['/nologo', '/s']
    : ['-s', '-j${min(Platform.numberOfProcessors, 8)}'];

/// Use the host defaults when generating Dart bindings. Cross-builds provide
/// an explicit OpenSSL target and environment.
Future<Directory> prepareOpenSsl(
  File archive,
  Directory temporary, {
  OpenSslTarget? target,
}) async {
  await _run('tar', ['-xzf', archive.path], temporary);
  final source = Directory.fromUri(temporary.uri.resolve('$opensslRelease/'));
  await _run(
    'perl',
    ['./Configure', ...?target?.options, ..._options],
    source,
    target?.environment,
  );
  await _run(
    target?.make ?? (Platform.isWindows ? 'nmake.exe' : 'make'),
    [..._makeOptions, 'build_generated'],
    source,
    target?.environment,
  );
  return source;
}

/// Compile only libcrypto. Publish to the cache after a successful build.
Future<File> buildCrypto(
  OpenSslTarget target,
  Directory cache, {
  Uri? localArchive,
}) async {
  // The Dart linker can run separately for debug and release builds even
  // when the OpenSSL compiler inputs are identical.
  final inputs = jsonEncode([
    opensslDigest,
    target.options,
    _options,
    target.environment,
    Platform.environment['PATH'],
    Platform.operatingSystemVersion,
    if (Platform.isWindows) ...[
      Platform.environment['VCToolsVersion'],
      Platform.environment['WindowsSDKVersion'],
    ],
  ]);
  final fingerprint = sha256.convert(utf8.encode(inputs));
  final extension = Platform.isWindows ? 'lib' : 'a';
  final library = File.fromUri(
    cache.uri.resolve('libcrypto-$fingerprint.$extension'),
  );
  // Always validate an explicit input. A cached binary needs no download.
  final cached = await library.exists();
  if (cached && localArchive == null) return library;
  final archive = await opensslSource(cache, localArchive: localArchive);
  if (cached) return library;
  // Keep the deep OpenSSL source tree out of Windows' nested hook directories.
  final temporary = await (Platform.isWindows ? Directory.systemTemp : cache)
      .createTemp('build-');
  try {
    final source = await prepareOpenSsl(archive, temporary, target: target);
    await _run(
      target.make,
      [..._makeOptions, 'libcrypto.$extension'],
      source,
      target.environment,
    );
    final result = File.fromUri(source.uri.resolve('libcrypto.$extension'));
    if (Platform.isWindows) {
      final staging = await cache.createTemp('incoming-');
      try {
        final copy = await result.copy(
          staging.uri.resolve('crypto.lib').toFilePath(),
        );
        return await copy.rename(library.path);
      } finally {
        await staging.delete(recursive: true);
      }
    }
    return await result.rename(library.path);
  } finally {
    await temporary.delete(recursive: true);
  }
}

Future<void> _run(
  String executable,
  List<String> arguments,
  Directory directory, [
  Map<String, String>? environment,
]) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: directory.path,
    environment: environment,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      arguments,
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }
}
