// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:convert';
import 'dart:io';

import 'package:diffie_hellman_native/src/hook/native_target.dart';
import 'package:diffie_hellman_native/src/hook/openssl_source.dart';
import 'package:diffie_hellman_native/src/hook/prebuilt.dart';
import 'package:diffie_hellman_native/src/hook/prebuilt.g.dart';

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
  const project = 'https://github.com/$releaseRepository';
  const source = '$opensslReleases/tag/$opensslRelease';
  const package = '$project/blob/$releaseTag/packages/$libraryName';
  final checksums = releaseDirectory.resolve('SHA256SUMS');
  final build = '$project/actions/runs/$runId';
  final body =
      '''
Built `libcrypto` from the [official **OpenSSL** $opensslVersion sources]($source) for Android, iOS, Linux, macOS and Windows.
Each native binary exports only the functions `$libraryName` needs for X25519, X448 and P-256.

For browsers, deploy `runtime.mjs` and `crypto.wasm` together to run the same curves with OpenSSL WebAssembly.

[Build]($build) · [Checksums]($checksums) · [Platforms]($package/README.md#use-local-binaries) · [Browser setup]($package/README.md#browser-setup) · [Verify a file](https://cli.github.com/manual/gh_release_verify-asset)

<details>
<summary>Verification and licenses</summary>

The Dart build hook checks each native binary’s size and SHA-256 digest.
Verify manual downloads against `SHA256SUMS`. Redistribute the applicable licenses and web notices with the files.

**OpenSSL** is a registered trademark of the OpenSSL Software Foundation.
This project is not affiliated with or endorsed by the **OpenSSL** Project.
</details>''';
  final revision = releaseTag.split('-').last;
  return {
    'name': 'libcrypto $opensslVersion · X25519, X448 & P-256 · $revision',
    'body': body,
  };
}
