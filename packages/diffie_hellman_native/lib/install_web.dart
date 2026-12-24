// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

/// Build-time installer for applications serving their own web directory.
///
/// Run on the Dart VM. The package URI also works in a web build pipeline
/// without running build hooks for the machine doing the installation.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman_native/src/third_party/web_assets.g.dart';

/// Install both assets together for Dart web applications without Flutter.
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1 || arguments.single.isEmpty) {
    stderr.writeln(
      'Pass one destination directory.\n'
      '  dart run diffie_hellman_native:web <new directory>\n'
      'To skip native build hooks, run\n'
      '  dart --packages=.dart_tool/package_config.json '
      'package:diffie_hellman_native/install_web.dart <new directory>',
    );
    exitCode = 64;
    return;
  }
  final target = Directory(arguments.single).absolute;
  final type = await FileSystemEntity.type(target.path, followLinks: false);
  if (type != FileSystemEntityType.notFound) {
    if (type == FileSystemEntityType.directory && await _matches(target)) {
      stdout.writeln('Web assets already installed.');
      return;
    }
    stderr.writeln('Choose a new directory. Existing files were not changed.');
    exitCode = 1;
    return;
  }

  final parent = await target.parent.create(recursive: true);
  final staging = await parent.createTemp('.diffie-hellman-');
  try {
    for (final name in webAssetHashes.keys) {
      final uri = Uri.parse('package:diffie_hellman_native/assets/$name');
      final source = await Isolate.resolvePackageUri(uri);
      if (source == null || !source.isScheme('file')) {
        throw StateError('Cannot locate the installed web assets.');
      }
      await File.fromUri(source).copy(staging.uri.resolve(name).toFilePath());
    }
    if (!await _matches(staging)) {
      throw StateError('Web asset integrity check failed.');
    }
    await staging.rename(target.path);
  } finally {
    if (await staging.exists()) await staging.delete(recursive: true);
  }
  stdout.writeln('Installed the web worker and OpenSSL module.');
}

Future<bool> _matches(Directory directory) async {
  for (final entry in webAssetHashes.entries) {
    final file = File.fromUri(directory.uri.resolve(entry.key));
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      return false;
    }
    final actual = await sha256.bind(file.openRead()).first;
    if (actual.toString() != entry.value) return false;
  }
  return true;
}
