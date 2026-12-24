# Native library for diffie_hellman

This package supplies the optional OpenSSL library for X25519 and X448 in
[diffie_hellman](https://pub.dev/packages/diffie_hellman). All public
Dart types live in the main package. Applications that only need
finite-field groups can omit this dependency.

## Installation

Use Dart 3.13 or later in the 3.x series. Add both dependencies to the
application's `pubspec.yaml`.

```yaml
dependencies:
  diffie_hellman: ^2.2.0
  diffie_hellman_native: ^0.1.0
```

For a local checkout use paths to `diffie_hellman` and
`diffie_hellman/packages/diffie_hellman_native` respectively.
Run `dart pub get` or `flutter pub get`. Only import the main package.

```dart
import 'package:diffie_hellman/diffie_hellman.dart';

void main() {
  const curve = EcdhCurve.x25519;
  if (!EcdhEngine.supports(curve)) {
    throw UnsupportedError('This protocol requires X25519.');
  }
  final local = EcdhEngine.generate(curve);
  try {
    print(local.publicKey.toPem());
  } finally {
    local.dispose();
  }
}
```

### Choose native features

The application controls which families to build, even when another package
depends on `diffie_hellman_native`. Configure the [Dart build hook](https://dart.dev/tools/hooks)
in the top-level `pubspec.yaml`. For a Pub workspace, use the workspace root.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      features: [ecdh]
```

| Setting | Result on supported targets |
|---|---|
| Omit `features` | Enable `ecdh` by default |
| `features: [ecdh]` | Build X25519 and X448 together, including encrypted private key backups |
| `features: []` | Skip OpenSSL entirely, including the compiler lookup and any `openssl_archive` setting |

Use `[]` to disable native operations for **all** consumers in the app.
Dart treats a blank or `null` value like an omitted setting. The package
stays in the dependency graph with its Dart version requirement. Check
`EcdhEngine.supports(curve)` before use. Public key formats and finite-field
operations remain available.

The only supported family name is `ecdh`. Choose the individual curve in
Dart. Unknown names, including individual curves, and malformed lists
fail the native build. After changing the setting, run `dart pub get`
or `flutter pub get` and rebuild the application.

On macOS, Flutter 3.50.4 can leave an empty framework directory after
disabling the native library. To prevent a signing error, run `flutter clean`
in the app before `flutter pub get` when switching to `features: []`.

### Choose how to obtain OpenSSL

`features` selects the algorithms. `build_mode` selects how to bundle them.
The app always calls the same Dart API. The hook runs during the build.
There is no network access at runtime and no system OpenSSL dependency.

| `build_mode` | Input | When to use it |
|---|---|---|
| `source` | Official OpenSSL 4.1.1 source, optionally from `openssl_archive` | Compile for your deployment environment |
| `local` | `local_path` to a pinned file or a directory of release files | Offline or centrally provisioned builds |
| `fetch` (published targets) | One pinned library per target, optionally from `release_base_url` | Reuse a prebuilt library without compiling OpenSSL |

While the Windows release is under review, Windows builds default to
`source`. To use the candidate DLLs, select `local` with the matching files
or `fetch` with a verified HTTPS mirror. Public downloads on other platforms
continue to use the [verified binaries](https://github.com/Xeertz-Org/diffie_hellman/releases/tag/libcrypto-4.1.1-r1)
at build time. When the deployment version or sanitizer needs a custom
build, the hook selects `source` unless a mode is explicit. Flutter still
needs the tools for building and signing the app.

#### Use local binaries

Download the release files into a directory. The hook selects one file
per target. For a single target, `local_path` can also point to the file
itself. Paths are relative to the application or workspace pubspec.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      features: [ecdh]
      build_mode: local
      local_path: vendor/native
```

| Target | File names in the directory | Prebuilt minimum |
|---|---|---|
| Android | `libcrypto-android-{arm,arm64,x64}.so` | Android API level 21 |
| iOS device | `libcrypto-ios-arm64.dylib` | iOS 12 |
| iOS simulator | `libcrypto-ios-simulator-{arm64,x64}.dylib` | iOS 14 for arm64, iOS 12 for x64 |
| Linux | `libcrypto-linux-{arm64,x64}.so` | GNU C Library (glibc) 2.34 |
| macOS | `libcrypto-macos-{arm64,x64}.dylib` | macOS 11 |
| Windows | `libcrypto-windows-{arm64,x64}.dll` | Windows 10 (x64), Windows 11 (ARM64) |

Braces list alternatives. Use the actual release names. The hook bundles the
chosen file as `libdiffie_hellman_native.so`, `libdiffie_hellman_native.dylib`
or `diffie_hellman_native.dll`. These binaries expose only the
package's versioned symbols. They cannot replace a system `libcrypto`.

Linux builds for older glibc versions or other C libraries must select
`source` explicitly. The hook cannot determine the C library on the end user's
device. For targets with a compiler sanitizer enabled, select `source`.

#### Fetch a verified binary

By default `fetch` uses the versioned GitHub release. To use a private mirror,
provide its HTTPS directory containing those same files. Omit credentials,
query strings and fragments. The example uses a placeholder host.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: fetch
      release_base_url: https://artifacts.example.org/libcrypto-4.1.1-r2/
```

The package pins each file's size and SHA-256 digest in
`hook/src/prebuilt.g.dart`. These checks apply to local files, downloads
and cache hits whenever the hook runs. The build reuses verified downloads
across debug and release builds in the same project. A mismatched binary,
a failed download or conflicting options stop the build. There is no
automatic retry with a different provider. Remove a damaged cache entry
and rebuild. To use your own compiler settings, build from source.

#### Compile from source

The hook verifies the official OpenSSL source archive (about 53 MiB) before
extraction. It compiles libcrypto once for matching inputs. Install
`tar`, Perl 5, Make (NMAKE on Windows) and a C toolchain.

| Target | Source build requirements |
|---|---|
| Android | Flutter and the Android Native Development Kit (NDK) on macOS or Linux |
| iOS | Flutter and Xcode on macOS |
| macOS | Xcode command line tools |
| Linux | Matching Linux host with Clang |
| Windows x64 | Visual Studio C++ build tools, Windows SDK, native Perl and NASM |
| Windows ARM64 | Visual Studio C++ ARM64 build tools, Windows SDK, native Perl and `clang-cl` |

For Windows source builds, place Perl and the assembler on `PATH`. The hook
uses the Visual Studio environment selected by the build system or discovers
it with `vswhere`. A prebuilt DLL needs no OpenSSL installation, Perl or
assembler. Flutter still requires its usual Windows desktop build tools.

On Debian or Ubuntu, install `build-essential`, `clang`, `perl`, `tar`, `gzip` and
`ca-certificates`. For an offline build, supply a local copy of the
[official archive](https://github.com/openssl/openssl/releases/download/openssl-4.1.1/openssl-4.1.1.tar.gz).
Setting `openssl_archive` alone also selects `source`.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: source
      openssl_archive: vendor/openssl-4.1.1.tar.gz
```

On the web and other unsupported targets the hook produces no library.
Finite-field operations and public key formats remain available.
`EcdhEngine.isAvailable` returns false and attempts to create an ECDH engine
throw `UnsupportedError`. For a command-line app, use `dart build cli` and
ship the complete bundle, including its `lib` directory. Flutter bundles
the library automatically.

## Native library

Xeertz-Org builds the release files from the same verified **OpenSSL** sources
as the local build. The build first creates a static `libcrypto` archive. It links
the required code into a platform-specific dynamic library with a private,
versioned set of exported symbols. The main package uses Dart's foreign
function interface (`dart:ffi`) to call these functions directly. It checks
the entire interface, the OpenSSL version and the algorithms available for
each curve before accepting a private key. The checks run once per isolate
on first use. Key agreement never switches to a system OpenSSL installation
or another curve.

X25519 and X448 implement classical elliptic-curve Diffie-Hellman (ECDH).
They provide no post-quantum protection.

## Derive a key

Authenticate the peer's public key and the session parameters in your
protocol. For example, verify a signature over the handshake. An exchange
alone cannot establish the peer's identity.

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Uint8List agree(
  EcdhEngine local,
  Uint8List authenticatedPeerBytes,
  Uint8List sessionSalt,
) {
  final peer = EcdhPublicKey.fromBytes(
    authenticatedPeerBytes,
    curve: local.curve,
  );
  return local.deriveKey(
    peer,
    salt: sessionSalt,
    info: utf8.encode('example/v1/session'),
  );
}
```

Use `EcdhEngine.generate(curve)` with the curve agreed by your protocol,
either `EcdhCurve.x25519` or `EcdhCurve.x448`. If the curve is fixed,
you can call `X25519Engine.generate()` or `X448Engine.generate()` directly.
Share `local.publicKey.bytes` and call `local.dispose()` in a `finally` block.
The [runnable example](example/example.dart) creates both peers and a
fresh public session salt using the system random number generator.

## Derive separate sending and receiving keys

```dart
final keys = local.deriveDirectionalKeys(
  peer,
  salt: sessionSalt,
  sendInfo: utf8.encode('example/v1/client-to-server'),
  receiveInfo: utf8.encode('example/v1/server-to-client'),
);
```

Reverse the labels at the server. Client `send` equals server `receive`,
and client `receive` equals server `send`. The two labels must be distinct
and non-empty. The operation performs one agreement and one extraction,
then expands the two labels separately. Each result equals `deriveKey`
with that label as `info`.

## Interoperability

- Raw public and private keys use the byte order in
  [RFC 7748](https://www.rfc-editor.org/rfc/rfc7748.html#section-6).
  X25519 uses 32 bytes and X448 uses 56. Agreement rejects a mismatched
  curve or an all-zero shared secret.
- `toDer()` and `EcdhPublicKey.fromDer()` use the standard binary
  SubjectPublicKeyInfo encoding in
  [RFC 8410](https://www.rfc-editor.org/rfc/rfc8410.html#section-4).
  `toPem()` and `EcdhPublicKey.fromPem()` exchange a text `PUBLIC KEY` block.
- The package applies the extract-and-expand key derivation function
  [HKDF with SHA-256](https://www.rfc-editor.org/rfc/rfc5869.html).
  Use the raw agreement result as input key material. For the context,
  sort the two raw public keys lexicographically by unsigned byte. Concatenate
  the first key, the second key and the exact label bytes, without separators.
  This ordering is the convention used by this package. The public keys are
  **already included** when calling the Dart methods.
- Agree on a fresh public `salt`, the label encoding and the output length.
  Include protocol, version, roles and purpose in the labels. The default
  length is 32 bytes per key. Valid lengths are 1 through 8160. Shorter
  outputs are prefixes of longer ones with identical inputs.
- Each label can use up to 960 bytes for X25519 or 912 for X448, leaving
  the rest of the [OpenSSL context](https://docs.openssl.org/4.1/man7/EVP_KDF-HKDF/)
  for the two public keys. An empty salt and an empty single-key `info`
  are accepted for protocols that specify them.

## Key lifetime

Generate a fresh pair for each session. Keep the engine in one Dart isolate.
`dispose()` releases the private key and is safe to repeat. A native finalizer
provides a fallback. The public key remains readable after disposal.

For an existing raw private key, use
`EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve)`. OpenSSL derives the
public key. The caller owns the input and the returned application keys.
Protect them and erase mutable copies when done. Dart cannot guarantee
erasure of all copies.

Private key export is disabled by default. The engine never returns an
unencrypted private key or a raw shared secret. This is an API restriction.
The native memory belongs to the application process.

## Optional encrypted backups

Only persist a pair if the protocol needs the same public key after a restart.
Enable export when creating that engine. The same option is available on the
curve-specific constructors and when importing existing private bytes.

```dart
final local = EcdhEngine.generate(curve, exportable: true);
try {
  final backup = local.exportEncryptedPrivateKey(password: password);
  // Store backup.toDer() or backup.toPem() with integrity protection.
  // Keep local.publicKey.toDer() as a trusted record of the local identity.
} finally {
  local.dispose();
}
```

On the next launch, obtain the password from a separate protected source.
Pass the trusted **local** public key. It determines the curve. OpenSSL
decrypts the private key in native memory. The engine checks its algorithm
and public key before allowing an exchange.

```dart
final local = EcdhEngine.fromEncryptedPrivateKey(
  EcdhEncryptedPrivateKey.fromDer(encryptedDer),
  password: password,
  expectedPublicKey: EcdhPublicKey.fromDer(trustedPublicDer),
);
try {
  // Use local.deriveKey(...) or local.deriveDirectionalKeys(...).
} finally {
  local.dispose();
}
```

- Use a strong secret in a `Uint8List` of 1 to 1024 bytes. For example, use
  32 random bytes held in the platform's protected storage. The library uses
  the exact bytes, including zeros. Erase your mutable copy after use.
- Backups use [encrypted PKCS#8](https://www.rfc-editor.org/rfc/rfc5958.html#section-3).
  For text, use `toPem()` and `EcdhEncryptedPrivateKey.fromPem()` with the
  `ENCRYPTED PRIVATE KEY` label. Unencrypted private files are rejected.
- The [OpenSSL profile](https://docs.openssl.org/4.1/man1/openssl-pkcs8/)
  uses PBES2, PBKDF2-HMAC-SHA256 with 600,000 iterations, and AES-256-CBC.
  Every export gets a fresh 16-byte salt and initialization vector. Imports
  accept the same encoding with 600,000 to 1,000,000 iterations and an 8-
  or 16-byte salt. The optional [PBKDF2 key length](https://www.rfc-editor.org/rfc/rfc8018.html#appendix-A.2)
  may be omitted or set to 32 bytes, as in Java's SunJCE provider.
  Set `-v2 aes-256-cbc -v2prf hmacWithSHA256 -iter 600000` when using
  `openssl pkcs8 -topk8`.
- AES-CBC does not authenticate a backup. Verify storage integrity before
  opening it. For example, compare the SHA-256 digest of the encrypted DER
  with one kept alongside the file length and local public key in a
  separate trusted record. Protect that record against substitution.
  Never offer decryption of untrusted files as a network service.
- A restored engine has export disabled by default. To change a password,
  restore with `exportable: true`, make a new backup and verify it before
  replacing the old one. Old copies still open with the old password.
- The package leaves storage and secret recovery to the application.
  Losing the password or the backup prevents recovery from that copy.
  These operations are synchronous and intentionally expensive. On Flutter,
  create, use and dispose the engine in the same worker isolate. See the
  [runnable example](example/persistence.dart), which writes only encrypted
  bytes to a temporary file and keeps the trusted record in memory.

## Development

Run these commands from this directory in a repository checkout. The local
`pubspec_overrides.yaml` selects the adjacent main package for examples and
tests. It is excluded from publication. The interoperability tests
need an OpenSSL 3 or later executable. Set the `OPENSSL` environment variable
to a specific executable to require those tests.

```sh
dart pub get
dart analyze --fatal-infos
dart test -r expanded
dart run example/example.dart
dart run example/persistence.dart
dart build cli --target tool/performance_delta.dart --output build/benchmark
build/benchmark/bundle/bin/performance_delta
```

The benchmark verifies its outputs against published examples before timing.
Use `--raw` on the compiled executable to collect individual samples.

To update the bindings, verify the upstream release signature and checksum
using the [OpenSSL release keys](https://openssl-library.org/source/).
Update the release, byte count and checksum in `hook/src/openssl_source.dart`.
Run `dart run tool/ffigen.dart` with libclang installed. An optional archive
path avoids the generator download. The tool builds temporary headers and
regenerates the bindings and symbol checks in the main package and the
export mapping in this package, each under `lib/src/third_party`. Increase
the symbol prefix version for an incompatible native interface. Rerun the
tests and platform builds after an update.

### Prepare a binary release

Binary tags follow `libcrypto-<OpenSSL version>-r<revision>`, independently
of the Dart package version. Start with `r1` for each OpenSSL version. For a
new build of the same version, increment `_revision` in
`tool/prepare_release.dart`. Reuse the same release for Dart-only changes.
When adding a target, keep unchanged binaries on the published release
only if every existing digest matches. Build unpublished targets from
source by default. For changes to existing binaries, stage the entire
release with `defaultDistribution` set to `Distribution.source`.

Run `Native release candidates` on the protected default branch. If Apple
silicon runners are unavailable, select **Build Apple targets on Intel Macs**.
This changes the host for the five Apple builds. The same twelve targets and
verification steps apply. Always review the files from the chosen run.

The workflow builds all twelve targets through the same hook as an application,
checks their exports and runs the Linux and Windows tests. Download the
`release-candidate` artifact into an empty `build/candidate` directory
in this package. Record the run ID.

For a local rehearsal, build each target on a suitable host. Use a matching
Linux host for Linux, macOS for Apple targets and `ANDROID_NDK_ROOT` for
Android. Use a Windows host with the tools above for Windows. Pass an
optional source archive after the output directory.
Collect all twelve outputs from the same revision before preparing the checksums,
licenses and proposed pins. `--packages` avoids a separate build for the host.

```sh
dart --packages=.dart_tool/package_config.json tool/build_native.dart macos-arm64 build/candidate
# After collecting all twelve libraries
dart --packages=.dart_tool/package_config.json tool/prepare_release.dart build/candidate
```

Review the source revision, target platforms, exported symbols and checksums.
Test the actual candidate binaries on their targets. Compare
`prebuilt.g.dart.txt` with `hook/src/prebuilt.g.dart` before applying the
proposal. The check recomputes the pins and validates the licenses and
checksums without modifying the candidate.

```sh
cp build/candidate/prebuilt.g.dart.txt hook/src/prebuilt.g.dart
dart --packages=.dart_tool/package_config.json tool/prepare_release.dart --check build/candidate
dart --packages=.dart_tool/package_config.json tool/build_native.dart --verify-local build/candidate
```

### Release the approved binaries

1. Enable [immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases).
   Configure the `native-release` GitHub environment with a required reviewer
   and restrict deployments to the protected default branch.
2. Merge only the reviewed `hook/src/prebuilt.g.dart` change from the workflow
   candidate. Keep the same run ID. If any other files changed, build and
   review a new candidate.
3. Run `Prepare native release` from the default branch with that ID.
   Review the generated title, notes and checksums in the workflow summary.
   The notes summarize the build and link the official source release,
   build run, checksums and verification instructions. The write job uploads
   the twelve individual libraries, `SHA256SUMS` and both licenses. It leaves
   the proposal out of the release.
4. From a clean checkout of the reviewed revision, run the following at
   the repository root with Bash, Dart, GitHub CLI (`gh`), `jq` and `shasum`.
   Use a maintainer account with administrative read access to check
   immutability and write access to publish. The first command only checks
   the draft. Run the second command only after approving publication.

```sh
(cd packages/diffie_hellman_native && dart pub get)
bash .github/scripts/native-release.sh --check libcrypto-4.1.1-r2
bash .github/scripts/native-release.sh --publish libcrypto-4.1.1-r2
```

Publication checks all 15 attachments again, verifies the GitHub release
attestation and checks all twelve public downloads against the reviewed pins.
Avoid concurrent edits to the draft. If you edit the release notes, check
that the tag and target commit are still correct before publishing.
GitHub may take a few seconds to issue the attestation. The script retries
only the verification. If it still fails, inspect the published release
and run the read-only check.

```sh
bash .github/scripts/native-release.sh --verify libcrypto-4.1.1-r2
```

Keep published assets unchanged. A change to the binaries requires a new
binary tag. After successful verification, set `publishedRelease`
in `hook/src/prebuilt.dart` to the exact tag just verified. Enable
`Distribution.fetch` for all supported targets. Update the installation
notes and changelog, then rerun the tests and package checks.

### Check and publish the Dart packages

From the repository root, prepare both distributions with Dart 3.14.5.
Pub normally reads ignore rules up to the Git root. The helper stages an
isolated copy, runs `dart pub publish --dry-run` and compares the files
in each archive with the source tree. No binaries, workspace overrides
or parent package files should enter the native archive.

```sh
mkdir -p build/packages
bash .github/scripts/package.sh diffie_hellman build/packages
bash .github/scripts/package.sh diffie_hellman_native build/packages
```

These commands and the manual `Check or publish a Dart package` workflow
produce `.preview.tar.gz` files for testing. Use a clean, reviewed checkout
for publication. Publish `diffie_hellman` first. For a new package,
[Dart requires a manual first publication](https://dart.dev/tools/pub/automated-publishing).
Prepare the final native archive only after the main package is available
on pub.dev. The release check resolves dependencies without the local
override, verifies the immutable release and tests all twelve downloads with
the default settings. Stop if any check fails.

```sh
bash .github/scripts/package.sh --release diffie_hellman_native build/packages
```

Review the archive and run
`dart pub publish --from-archive=build/packages/diffie_hellman_native.tar.gz`
when ready to confirm publication.

For later versions, configure a `pub-dev` environment with a required
reviewer and protect both publication tag patterns. In each package's
pub.dev administration settings, authorize the repository and its own tag
pattern. Use `pub-diffie_hellman-v{{version}}` for the main package and
`pub-diffie_hellman_native-v{{version}}` for this one. Creating a matching
protected tag on a reviewed default-branch revision starts the checks.
Only the approved publish job gets a short-lived identity token. The
binary release tag never triggers a Dart publication.

## Licenses

The Dart package uses the [BSD 3-Clause License](LICENSE).
OpenSSL is distributed under the [Apache License 2.0](third_party/openssl/LICENSE.txt).
Include both licenses when distributing a binary that contains OpenSSL.

**OpenSSL** is a registered trademark of the OpenSSL Software Foundation.
This project is not affiliated with or endorsed by the **OpenSSL** Project.
