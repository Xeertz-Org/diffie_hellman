// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

/// Build-time installer for applications serving their own web directory.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman/src/third_party/dh_worker.g.dart';

/// Installs the standalone finite-field worker for Dart web applications.
Future<void> main(List<String> arguments) async {
  if (arguments.length != 1 || arguments.single.isEmpty) {
    stderr.writeln(
      'Pass one destination directory.\n'
      '  dart run diffie_hellman:web <new directory>\n'
      'To skip native build hooks, run\n'
      '  dart --packages=.dart_tool/package_config.json '
      'package:diffie_hellman/install_web.dart <new directory>',
    );
    exitCode = 64;
    return;
  }
  final target = Directory(arguments.single).absolute;
  final type = await FileSystemEntity.type(target.path, followLinks: false);
  if (type != FileSystemEntityType.notFound) {
    if (type == FileSystemEntityType.directory && await _matches(target)) {
      stdout.writeln('Web worker already installed.');
      return;
    }
    stderr.writeln('Choose a new directory. Existing files were not changed.');
    exitCode = 1;
    return;
  }
  final source = await Isolate.resolvePackageUri(
    Uri.parse('package:diffie_hellman/assets/dh.mjs'),
  );
  if (source == null || !source.isScheme('file')) {
    throw StateError('Cannot locate the installed worker.');
  }
  final parent = await target.parent.create(recursive: true);
  final staging = await parent.createTemp('.diffie-hellman-');
  try {
    await File.fromUri(source).copy(staging.uri.resolve('dh.mjs').toFilePath());
    if (!await _matches(staging)) {
      throw StateError('Web worker integrity check failed.');
    }
    await staging.rename(target.path);
  } finally {
    if (await staging.exists()) await staging.delete(recursive: true);
  }
  stdout.writeln('Installed the finite-field web worker.');
}

Future<bool> _matches(Directory directory) async {
  final file = File.fromUri(directory.uri.resolve('dh.mjs'));
  if (await FileSystemEntity.type(file.path, followLinks: false) !=
      FileSystemEntityType.file) {
    return false;
  }
  return (await sha256.bind(file.openRead()).first).toString() == dhWorkerHash;
}
