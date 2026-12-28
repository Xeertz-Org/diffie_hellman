// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman_native/src/hook/build_crypto.dart';
import 'package:diffie_hellman_native/src/hook/openssl_source.dart';
import 'package:diffie_hellman_native/src/hook/openssl_target.dart';
import 'package:diffie_hellman_native/src/third_party/openssl.record_use_mapping.g.dart';
import 'package:diffie_hellman_native/src/third_party/web_assets.g.dart';

const _dart = '3.14.5';
const _emscripten = '7.0.5';
const _worker = 'tool/ecdh_worker.dart';
const _package = 'packages/diffie_hellman_native';
const _module = 'crypto.wasm';
const _runtime = 'runtime.mjs';
const _names = [_module, _runtime];
final _root = Platform.script.resolve('../../../');
final _assets = Directory.fromUri(_root.resolve('$_package/lib/assets'));
final _pins = File.fromUri(
  _root.resolve('$_package/lib/src/third_party/web_assets.g.dart'),
);

/// Regenerate the browser pair in a checkout, compare a clean rebuild
/// (--check), or verify the pinned inputs and files without emcc (--verify).
Future<void> main(List<String> args) async {
  if (!await File.fromUri(_root.resolve(_worker)).exists()) {
    throw StateError('Run this tool from the diffie_hellman source checkout.');
  }
  if (args case ['--verify']) {
    await _verify();
    return;
  }
  final check = args.firstOrNull == '--check';
  final options = check ? args.skip(1) : args;
  const prefix = '--openssl-archive=';
  final archive = options.singleOrNull;
  if (options.isNotEmpty &&
      (archive == null || !archive.startsWith(prefix) || archive == prefix)) {
    throw ArgumentError(
      'Usage: dart tool/build_web.dart [--check] [--openssl-archive=<path>]\n'
      '       dart tool/build_web.dart --verify',
    );
  }
  if (!(Platform.isLinux || Platform.isMacOS) ||
      Platform.version.split(' ').first != _dart ||
      !(await _run('emcc', ['--version'])).contains(' $_emscripten ')) {
    throw StateError(
      'Use Dart $_dart and Emscripten $_emscripten on Linux or macOS.',
    );
  }

  final scratch = await Directory.systemTemp.createTemp('libcrypto-web-');
  try {
    final local = archive == null
        ? null
        : File(archive.substring(prefix.length)).absolute.uri;
    final tar = await opensslSource(scratch, localArchive: local);
    final source = await prepareOpenSsl(
      tar,
      scratch,
      target: OpenSslTarget.wasm,
    );
    final library = await compileCrypto(source, OpenSslTarget.wasm);
    await _link(scratch, library);
    final module = File.fromUri(scratch.uri.resolve(_module));
    final sources = await _compileWorker(scratch, module);
    final manifest = await _manifest(sources, scratch.uri);
    if (check) {
      await _verify(rebuilt: manifest);
    } else {
      await _checkDestination();
      await _assets.create(recursive: true);
      for (final name in _names) {
        final input = File.fromUri(scratch.uri.resolve(name));
        final output = File.fromUri(_assets.uri.resolve(name));
        await output.writeAsBytes(await input.readAsBytes());
      }
      await _pins.writeAsString(manifest);
    }
  } finally {
    await scratch.delete(recursive: true);
  }
}

// Only layout and constants are target-specific. All cryptographic symbols
// come directly from the same unmodified OpenSSL library as the native build.
const _metadata = {
  'dh_param_size': 'sizeof(OSSL_PARAM)',
  'dh_extract_only': 'EVP_KDF_HKDF_MODE_EXTRACT_ONLY',
  'dh_expand_only': 'EVP_KDF_HKDF_MODE_EXPAND_ONLY',
  'dh_keypair': 'EVP_PKEY_KEYPAIR',
  'dh_public_key': 'EVP_PKEY_PUBLIC_KEY',
  'dh_openssl_version': 'OPENSSL_VERSION_NUMBER',
};

Future<void> _link(Directory scratch, File library) async {
  final metadata = StringBuffer('''
#include <openssl/core.h>
#include <openssl/evp.h>
#include <openssl/kdf.h>
#include <openssl/opensslv.h>

_Static_assert(sizeof(void *) == 4 && sizeof(size_t) == 4 && sizeof(int) == 4
    && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "Expected wasm32");
''');
  for (final entry in _metadata.entries) {
    metadata.writeln('unsigned ${entry.key}(void) { return ${entry.value}; }');
  }
  await File.fromUri(scratch.uri.resolve('metadata.c'))
      .writeAsString(metadata.toString());
  final exports = [
    for (final name in [...recordUseMapping.keys, ..._metadata.keys]) '_$name',
    '_malloc',
    '_free',
  ];
  await _run('emcc', [
    '-I${library.parent.path}/include',
    'metadata.c',
    library.path,
    '--no-entry',
    '-Oz',
    '-flto',
    '-sEXPORTED_FUNCTIONS=${jsonEncode(exports)}',
    '-sEXPORTED_RUNTIME_METHODS=HEAPU8',
    '-sENVIRONMENT=worker',
    '-sEXPORT_ES6',
    '-sMODULARIZE',
    '-sDYNAMIC_EXECUTION=0',
    '-sFILESYSTEM=0',
    '-sALLOW_MEMORY_GROWTH=1',
    '-sMALLOC=emmalloc',
    '-sASSERTIONS=0',
    '-sINCOMING_MODULE_JS_API=wasmBinary',
    '-sEXPORT_NAME=createCrypto',
    '-o',
    'crypto.mjs',
  ], directory: scratch);
}

Future<List<String>> _compileWorker(Directory scratch, File module) async {
  final worker = File.fromUri(scratch.uri.resolve('worker.js'));
  await _run(Platform.resolvedExecutable, [
    'compile',
    'js',
    '-O2',
    '--csp',
    '--no-source-maps',
    '-Ddiffie_hellman.wasm.sha256=${await _sha256(module)}',
    '-Ddiffie_hellman.wasm.size=${await module.length()}',
    _worker,
    '-o',
    worker.path,
  ], directory: Directory.fromUri(_root));
  final loader = File.fromUri(scratch.uri.resolve('crypto.mjs'));
  await File.fromUri(scratch.uri.resolve(_runtime)).writeAsString('''
/* OpenSSL $opensslVersion, Emscripten $_emscripten, Dart $_dart. See third_party. */
${await loader.readAsString()}
globalThis.createCrypto = createCrypto;
${await worker.readAsString()}''');

  // Record only the worker's transitive project sources, never machine paths,
  // SDK/cache files, unrelated native manifests or an application's lockfile.
  final dependencies = await File('${worker.path}.deps').readAsLines();
  final root = _root.toString();
  final paths = {
    for (final line in dependencies)
      if (line.endsWith('.dart') &&
          (line.startsWith('${root}lib/') || line.startsWith('${root}tool/')))
        line.substring(root.length),
    '$_package/tool/build_web.dart',
    '$_package/lib/src/hook/build_crypto.dart',
    '$_package/lib/src/hook/openssl_source.dart',
    '$_package/lib/src/hook/openssl_target.dart',
    '$_package/lib/src/third_party/openssl.record_use_mapping.g.dart',
  };
  if (!paths.contains(_worker)) {
    throw StateError('Missing worker dependencies.');
  }
  return paths.toList()..sort();
}

Future<String> _sha256(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();

Future<String> _sourceHash(List<String> paths) async {
  final hashes = <String, String>{};
  for (final path in paths) {
    final contents = await File.fromUri(_root.resolve(path)).readAsString();
    final bytes = utf8.encode(contents.replaceAll('\r\n', '\n'));
    hashes[path] = sha256.convert(bytes).toString();
  }
  return sha256.convert(utf8.encode(jsonEncode(hashes))).toString();
}

Future<String> _manifest(List<String> paths, Uri directory) async {
  final hashes = {
    for (final name in _names)
      name: await _sha256(File.fromUri(directory.resolve(name))),
  };
  final digest = await _sourceHash(paths);
  return '''
// Generated by tool/build_web.dart. See LICENSE for the BSD 3-Clause license.

const webAssetHashes = {
${hashes.entries.map((e) => "  '${e.key}':\n      '${e.value}',").join('\n')}
};

const webSourceHash =
    '$digest';

const webSourcePaths = [
${paths.map((path) => "  '$path',").join('\n')}
];
''';
}

// Flutter can include the entire directory. Refuse unreviewed siblings and
// avoid following links when replacing either the assets or their pins.
Future<void> _checkDestination() async {
  if (await FileSystemEntity.isLink(_assets.path) ||
      await FileSystemEntity.isLink(_pins.path)) {
    throw StateError('Unexpected web asset link.');
  }
  if (!await _assets.exists()) return;
  await for (final entry in _assets.list(followLinks: false)) {
    if (entry is! File || !_names.contains(entry.uri.pathSegments.last)) {
      throw StateError('Unexpected web asset: ${entry.path}');
    }
  }
}

Future<void> _verify({String? rebuilt}) async {
  await _checkDestination();
  final expected = (await _pins.readAsString()).replaceAll('\r\n', '\n');
  if ((rebuilt != null && rebuilt != expected) ||
      await _manifest(webSourcePaths, _assets.uri) != expected) {
    throw StateError('Web assets are stale. Run dart tool/build_web.dart.');
  }
  stdout.writeln('Verified OpenSSL $opensslVersion web assets and inputs.');
}

Future<String> _run(
  String executable,
  List<String> arguments, {
  Directory? directory,
}) async {
  final result = await Process.run(
    executable,
    arguments,
    workingDirectory: directory?.path,
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      executable,
      arguments,
      '${result.stdout}\n${result.stderr}',
      result.exitCode,
    );
  }
  return result.stdout as String;
}
