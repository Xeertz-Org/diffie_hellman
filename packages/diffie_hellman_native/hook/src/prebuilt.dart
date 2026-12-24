// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';

import 'build_options.dart';
import 'native_target.dart';
import 'openssl_source.dart';
import 'prebuilt.g.dart';

const releaseRepository = 'Xeertz-Org/diffie_hellman';
// Keep published downloads active while a new target is being reviewed.
const publishedRelease = 'libcrypto-4.1.1-r1';
final releaseDirectory = _directory(releaseTag);

Uri _directory(String tag) =>
    Uri.https('github.com', '/$releaseRepository/releases/download/$tag/');

bool hasPublishedBinary(NativeTarget target) =>
    publishedRelease == releaseTag || target.os != OS.windows;

Future<void> bundlePrebuilt(
  BuildInput input,
  BuildOutputBuilder output,
  NativeTarget target,
  BuildOptions options,
) async {
  final pin = prebuiltFiles[target];
  if (pin == null || prebuiltSourceDigest != opensslDigest) {
    throw StateError('No verified $opensslRelease library for ${target.id}.');
  }
  if (options.mode == Distribution.fetch &&
      options.mirror == null &&
      !hasPublishedBinary(target)) {
    throw StateError(
      'No published binary for ${target.id}. Use build_mode: source or local.',
    );
  }
  final name = target.os.dylibFileName(libraryName);
  final local = options.path;
  final Uri destination;
  Uri? source;
  if (local != null) {
    final directory = Directory.fromUri(local);
    source = await directory.exists()
        ? directory.uri.resolve(target.filename)
        : local;
    output.dependencies.add(source);
    destination = input.outputDirectory.resolve('local/$name');
  } else {
    // Share verified bytes between debug and release builds of the same app.
    destination = input.outputDirectoryShared.resolve(
      'prebuilt/${pin.digest}/$name',
    );
  }
  final file = await pin.resolve(
    File.fromUri(destination),
    url: (options.mirror ?? _directory(publishedRelease)).resolve(
      target.filename,
    ),
    hint: 'Use build_mode: local with local_path or build_mode: source.',
    local: source,
  );
  output.assets.code.add(
    CodeAsset(
      package: input.packageName,
      name: assetName,
      linkMode: DynamicLoadingBundled(),
      file: file.uri,
    ),
  );
}
