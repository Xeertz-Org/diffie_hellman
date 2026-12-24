// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:convert';
import 'dart:io';

import '../hook/src/native_target.dart';
import '../hook/src/openssl_source.dart';
import '../hook/src/prebuilt.dart';
import '../hook/src/prebuilt.g.dart';

void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Usage: dart tool/release_notes.dart <build-run-id>');
  }
  final repository = Platform.environment['GITHUB_REPOSITORY'];
  if (repository != null && repository != releaseRepository) {
    throw StateError('Expected a build from $releaseRepository.');
  }
  stdout.writeln(jsonEncode(releaseNotes(args.single)));
}

/// Render GitHub release metadata from the reviewed build inputs.
Map<String, String> releaseNotes(String runId) {
  if (!RegExp(r'^[1-9][0-9]*$').hasMatch(runId)) {
    throw ArgumentError.value(runId, 'runId', 'Expected a build run ID.');
  }
  final publisher = releaseRepository.split('/').first;
  const project = 'https://github.com/$releaseRepository';
  const source = '$opensslReleases/tag/$opensslRelease';
  const package = '$project/blob/$releaseTag/packages/$libraryName';
  final checksums = releaseDirectory.resolve('SHA256SUMS');
  final build = '$project/actions/runs/$runId';
  final body =
      '''
[$publisher]($project) built these binaries for `$libraryName` from the [official **OpenSSL** $opensslVersion sources]($source).
They export selected `libcrypto` functions under package-specific names and cannot replace a system `libcrypto`.

The Dart build hook checks each binary’s size and SHA-256 digest. Include both licenses when redistributing the binaries.

[Build]($build) · [Checksums]($checksums) · [Platforms]($package/README.md#use-local-binaries) · [Verify a file](https://cli.github.com/manual/gh_release_verify-asset)

**OpenSSL** is a registered trademark of the OpenSSL Software Foundation.
This project is not affiliated with or endorsed by the **OpenSSL** Project.''';
  return {'name': 'libcrypto $opensslVersion · X25519 & X448', 'body': body};
}
