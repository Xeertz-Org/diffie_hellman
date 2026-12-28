# OpenSSL for diffie_hellman

Add this package to [diffie_hellman](https://pub.dev/packages/diffie_hellman)
to use **X25519, X448 and P-256** for elliptic-curve Diffie-Hellman (ECDH).
It supplies OpenSSL for native apps and browsers. All public Dart types
live in the main package. Apps that only use finite-field groups can omit
this dependency.

> [!WARNING]
> **Protecting saved private keys is your responsibility.** This package neither
> encrypts nor stores them. Use a new key for each exchange when you can.
> Otherwise keep the key in the platform's protected storage.
> See [long-lived keys](#long-lived-keys).

**On the web, all three curves require `EcdhSession`** with the
[browser files](#browser-setup). Finite-field agreement still works both
synchronously and asynchronously through the main package.

On native platforms, use `EcdhEngine` when you can block the caller.
Prefer `EcdhSession` for responsive user interfaces or shared native and
browser code. Both derive the same keys for the same inputs. See [choosing an engine or a session](https://github.com/Xeertz-Org/diffie_hellman/blob/master/README.md#choosing-an-engine-or-a-session).

## Installation

Use Dart 3.13 or later in the 3.x series. Add both dependencies to the
application's `pubspec.yaml`.

```yaml
dependencies:
  diffie_hellman: ^4.0.0
  diffie_hellman_native: ^0.3.0
```

**Upgrading from 0.2.0?** Update both packages together. P-256 requires
the `libcrypto-ecdh-4.1.1-r3` build. If you use `local_path` or a private
mirror, replace the binaries with r3 even for X25519 and X448. The default
download selects r3 automatically. For browsers, install the matching
[browser files](#browser-setup) in a new directory and deploy them with
the app. Older workers are incompatible even for X25519 and X448.

For a local checkout, point the main dependency at the repository root
and the optional one at `packages/diffie_hellman_native` inside it.
Run `dart pub get` or `flutter pub get`. The native example below only
imports the main package.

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

### Disable native OpenSSL

Native builds include all three curves by default. To skip OpenSSL for the
whole app, even when another package depends on `diffie_hellman_native`,
configure the [Dart build hook](https://dart.dev/tools/hooks) in your app's
`pubspec.yaml`. For a Pub workspace, use the workspace root.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      enabled: false
```

With `enabled: false`, the hook skips downloads, compiler lookup and all
other native build settings. The package still requires Dart 3.13 or later.
Public key formats, finite-field operations and [browser files](#browser-setup)
remain available.

To restore the default, omit `enabled` or set it to `true`. Use a boolean
without quotes. Dart treats a blank or `null` value like an omitted setting.
If you used a development version, replace `features: []` with
`enabled: false` or remove `features: [ecdh]`. The hook rejects any
non-null `features` value even when `enabled` is also present.

After changing the setting, run `dart pub get` or `flutter pub get` and
rebuild the application. On macOS, Flutter 3.50.4 can leave an empty
framework directory after disabling the native library. To prevent a signing
error, run `flutter clean` before `flutter pub get` when disabling OpenSSL.

To offer optional curves, check `EcdhEngine.supports(curve)` for a native
engine or `await EcdhSession.supports(curve, webAssets: files)` for a session.
Omit `webAssets` on native platforms. A browser check can load the files.
If the protocol requires a curve, open it directly and handle failure.

## Browser setup

Use `EcdhSession` with the two files in `lib/assets/`. Deploy both with
the matching client. The shared session API also supports `DhSession`
through the main package's separate finite-field worker. Only include
the files for the families your web app uses.

For manual deployment, the [GitHub release][binaries] includes the same
ECDH files as this package. Serve `runtime.mjs` and `crypto.wasm` together
from the app's origin. Check them against `SHA256SUMS` before deployment
and include both licenses and `NOTICE-ecdh.txt`. For finite-field sessions,
obtain `dh.mjs` separately from the main package.

The elliptic-curve worker runs
OpenSSL 4.1.1 compiled to WebAssembly, whether the app itself is compiled
to JavaScript or WebAssembly. All curves and directional derivation give
the same results as the native engines. Applications choose these files
explicitly. The native build hook does not bundle them.

### Dart web

For a browser-only app set [`enabled: false`](#disable-native-openssl) before
running `dart pub get`. This avoids preparing a native library for the
computer running `dart run`.

```sh
dart pub get
dart run diffie_hellman_native:web web/crypto
```

In a mixed app, keep native OpenSSL enabled. The standard command above
runs your app's build hooks for the host. To install just the browser files
without a native download or compiler, run the same installer directly
after `dart pub get` from the directory containing `.dart_tool/`.

```sh
dart --packages=.dart_tool/package_config.json package:diffie_hellman_native/install_web.dart web/crypto
```

Serve the resulting directory alongside the application. The installer
checks both files and accepts an identical installation. On upgrade, use
a new directory and switch both URLs together. It refuses to overwrite a
different installation. If your server already exposes package assets,
you can point to that same-origin directory directly.

```dart
final files = EcdhWebAssets.fromBase(Uri.base.resolve('crypto/'));
```

Use a trusted absolute directory ending in `/`. For a nested route,
resolve against the application's deployment base. Use the
`EcdhWebAssets(worker: ..., module: ...)` constructor for custom filenames.

### Flutter web

Declare the [package assets](https://docs.flutter.dev/ui/assets/assets-and-images#bundling-of-package-assets)
in your application's `pubspec.yaml`. The platform filter keeps them out
of native bundles. Flutter handles the files without the Dart copy command.

```yaml
flutter:
  assets:
    - path: packages/diffie_hellman_native/assets/
      platforms: [web]
```

Add `web` to the app with `flutter pub add web`. Call `ensureInitialized()`
on `WidgetsFlutterBinding`, then resolve the filenames in a web-only file.
This also handles `flutter build web --web-content-hash`.

```dart
import 'dart:ui_web' as ui;
import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:web/web.dart' as web;

EcdhWebAssets browserFiles() => EcdhWebAssets.flutter(
  ui.assetManager.getAssetUrl,
  base: Uri.parse(web.document.baseURI),
);
```

For a shared app, use a
[conditional import](https://dart.dev/tools/pub/create-packages#conditionally-importing-and-exporting-library-files)
with `dart.library.js_interop` to select this file. The native implementation
can return `null` from `EcdhWebAssets? browserFiles()`.

### Open a session

Pass the resolved files on web. Leave `webAssets` unset on native builds.

```dart
final local = await EcdhSession.generate(EcdhCurve.x25519, webAssets: files);
try {
  final peer = await exchangeAndAuthenticate(local.publicKey);
  final key = await local.deriveKey(peer, salt: sessionSalt, info: label);
  // Use the key locally. Erase mutable copies when done.
} finally {
  await local.dispose();
}
```

See the [session example](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/session.dart) for a local exchange.
A probe with `EcdhSession.supports` loads the worker when files are supplied.
Open directly when your protocol already specifies the curve. Missing
support raises `UnsupportedError`. A mismatched module raises `StateError`.
Treat both as failures and fix the installation before continuing.

### Deployment and trust

- Serve both files with the app over HTTPS or on localhost. Use a JavaScript
  media type for `runtime.mjs` and `application/wasm` for `crypto.wasm`.
  Module workers, WebAssembly and secure browser randomness must be available.
- For a restrictive Content Security Policy, allow local workers and fetches
  with `worker-src 'self'` and `connect-src 'self'`. The worker needs
  `script-src 'self' 'wasm-unsafe-eval'` for WebAssembly compilation.
  Serve one consistent policy on each response, including the worker.
- Trust the worker as application code. It checks the decoded size and
  SHA-256 digest of the module before use. A compromised page or worker
  can defeat that check. Never accept file locations from a peer.
- Concurrent sessions share a worker for the same pair of URLs. Each owns
  a separate private key in WebAssembly memory. The worker releases keys on
  disposal and stops after the last session. If it stops unexpectedly or
  fails to respond for 30 seconds with work pending, open new sessions.
  As with native operations, the library cannot guarantee erasure of every
  copy made by the runtime. Browsers offer no protected storage like a phone's,
  so prefer single-use keys there.

## Choose how to obtain OpenSSL

Use `build_mode` to choose how to bundle OpenSSL for native builds.
The app calls the same Dart methods in all three modes.
The build hook prepares the library before the app runs. Native apps need
neither a runtime download nor a system installation of OpenSSL.

| Mode | When to use it |
|---|---|
| [`fetch`](#fetch-a-verified-binary) | Download a verified library per target from GitHub or your own mirror. |
| [`local`](#use-local-binaries) | Build offline with a verified file or a directory of release files. |
| [`source`](#compile-from-source) | Compile the official OpenSSL 4.1.1 sources for your deployment environment. |

With no explicit mode, the hook downloads a verified binary for compatible
targets. It compiles from source if you supply `openssl_archive`, enable a
compiler sanitizer or target an Android or Apple version below the minimum
in the table. Flutter still needs the tools for building and signing the app.

[binaries]: https://github.com/Xeertz-Org/diffie_hellman/releases/tag/libcrypto-ecdh-4.1.1-r3

### Use local binaries

Download the [release files][binaries] for your targets into a directory.
For manual verification, compare each file's SHA-256 digest with the entry
in `SHA256SUMS`. The build hook independently checks the file size and digest
against the values pinned in this package.

The hook selects one file per target. For a single target, `local_path` can
also point to the file itself. Paths are relative to the application or
workspace pubspec.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: local
      local_path: vendor/native
```

| Target | File names | Minimum |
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

### Fetch a verified binary

By default `fetch` uses the versioned GitHub release. To use a private mirror,
provide its HTTPS directory containing those same files. Omit credentials,
query strings and fragments. On compatible targets, setting `release_base_url`
alone selects `fetch`. The example uses a placeholder host.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: fetch
      release_base_url: https://artifacts.example.org/libcrypto-ecdh-4.1.1-r3/
```

The package pins each file's size and SHA-256 digest in
`lib/src/hook/prebuilt.g.dart`. These checks apply to local files, downloads
and cache hits whenever the hook runs. The build reuses verified downloads
across debug and release builds in the same project. A mismatched binary,
a failed download or conflicting options stop the build. There is no
automatic retry with a different provider. Remove a damaged cache entry
and rebuild. To use your own compiler settings, build from source.

### Compile from source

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

The hook produces no native library for browsers. In a web app
`EcdhEngine.isAvailable` returns false. Use [asynchronous sessions](#browser-setup)
for the browser and the same public key formats on every platform.
For a native command-line app, use `dart build cli` and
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

X25519, X448 and P-256 implement classical elliptic-curve Diffie-Hellman (ECDH).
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
`EcdhCurve.x25519`, `EcdhCurve.x448` or `EcdhCurve.p256`. For a fixed curve,
call `X25519Engine.generate()`, `X448Engine.generate()` or `P256Engine.generate()`.
Share `local.publicKey.bytes` and call `local.dispose()` in a `finally` block.
The [runnable example](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/example.dart) creates both peers and a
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

- X25519 and X448 public and private keys use the byte order in
  [RFC 7748](https://www.rfc-editor.org/rfc/rfc7748.html#section-6).
  X25519 uses 32 bytes and X448 uses 56. Agreement rejects a mismatched
  curve or an all-zero shared secret.
- P-256 (secp256r1) requires a 32-byte big-endian private scalar in
  the range 1 to n − 1 and a 65-byte uncompressed public point (`04 || X || Y`).
  OpenSSL checks the point during agreement. The raw result is the 32-byte
  big-endian x-coordinate, including any leading zero bytes.
- `toDer()` and `EcdhPublicKey.fromDer()` use the standard binary
  SubjectPublicKeyInfo encoding in
  [RFC 8410](https://www.rfc-editor.org/rfc/rfc8410.html#section-4) for X25519
  and X448 or [RFC 5480](https://www.rfc-editor.org/rfc/rfc5480) for P-256.
  `toPem()` and `EcdhPublicKey.fromPem()` exchange a text `PUBLIC KEY` block.
- `deriveKey` and `deriveDirectionalKeys` apply the extract-and-expand function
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
- Each label can use up to 960 bytes for X25519, 912 for X448 or 894 for P-256, leaving
  the rest of the [OpenSSL context](https://docs.openssl.org/4.1/man7/EVP_KDF-HKDF/)
  for the two public keys. An empty salt and an empty single-key `info`
  are accepted for protocols that specify them.

## Key lifetime

Generate a fresh pair for each session unless your protocol needs a
[long-lived key](#long-lived-keys). Keep the engine in one Dart isolate.
`dispose()` releases the private key and is safe to repeat. A native finalizer
provides a fallback. The public key remains readable after disposal.

For an existing raw private key, use
`EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve)`. OpenSSL derives the
public key. The caller owns the input and the returned application keys.
Protect them and erase mutable copies when done. Dart cannot guarantee
erasure of all copies.

Neither interface exports a private key. The raw secret stays in OpenSSL
unless you call `deriveSharedSecret(peer)` on the engine or session. Only
use that method when a protocol specifies its own key derivation. Never use
the raw secret directly as an encryption key. Erase it after use.

## Long-lived keys

Only save a key if the protocol needs the same public key after a restart.
Create the private bytes yourself, save them and open them each time.

```dart
final secret = curve.generatePrivateKeyBytes();
// Save the bytes in your app's protected storage before opening them.
final local = await EcdhSession.fromPrivateKeyBytes(secret, curve: curve);
try {
  // Use local.publicKey, local.deriveKey(...) or local.deriveDirectionalKeys(...).
} finally {
  await local.dispose();
}
```

- **The bytes are the unencrypted private key.** This package neither encrypts
  nor stores them. See [where to keep them](https://github.com/Xeertz-Org/diffie_hellman/blob/master/README.md#single-use-or-long-lived-keys)
  on each platform.
- `EcdhEngine.fromPrivateKeyBytes` opens the same bytes synchronously on
  native platforms. OpenSSL derives the same public key every time.
- Save the public key too and compare it after opening. Damaged bytes can
  still open as a different identity.
- Agree on a fresh salt for every conversation. The same two pairs, salt and
  labels always produce the same key.
- A key created with `generate` cannot be saved later. Decide first.

See the [runnable example](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/persistence.dart),
which reopens a P-256 identity and agrees on a new key.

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
dart run example/session.dart
dart run example/persistence.dart
dart build cli --target tool/performance_delta.dart --output build/benchmark
build/benchmark/bundle/bin/performance_delta
```

The benchmark verifies its outputs against published examples before timing.
Use `--raw` on the compiled executable to collect individual samples.

To update the bindings, verify the upstream release signature and checksum
using the [OpenSSL release keys](https://openssl-library.org/source/).
Update the release, byte count and checksum in `lib/src/hook/openssl_source.dart`.
Run `dart run tool/ffigen.dart` with libclang installed. An optional archive
path avoids the generator download. The tool builds temporary headers and
regenerates the bindings and symbol checks in the main package and the
export mapping in this package, each under `lib/src/third_party`. Increase
the symbol prefix version for an incompatible native interface. Rerun the
tests and platform builds after an update.

### Rebuild the browser files

These are project builds from the same verified OpenSSL source archive as
the native libraries. The [OpenSSL platform policy](https://openssl-library.org/policies/general-supplemental/platforms/)
does not provide an upstream browser binary. The generated C code exposes
only header values and layout information. The worker calls the OpenSSL
functions through Dart JavaScript interop.

Use Dart 3.14.5, package `web` 1.1.2 and Emscripten 7.0.5 on macOS or Linux.
The browser build uses size optimization and link-time optimization.
Run the following from the repository root with `emcc` on the path.

```sh
dart pub get
cd packages/diffie_hellman_native
dart pub get
dart --packages=.dart_tool/package_config.json tool/build_web.dart --verify
dart --packages=.dart_tool/package_config.json tool/build_web.dart --check
dart test -p chrome -c dart2js,dart2wasm test/ecdh_session_test.dart test/web_assets_test.dart
```

`--verify` checks the pinned files and source inputs without Emscripten.
`--check` also rebuilds and compares both files. Omit the flag to regenerate
the pair and its manifest after a reviewed change. For an offline rebuild
append `--openssl-archive=/path/to/openssl-4.1.1.tar.gz`. Keep the toolchain,
worker dependencies and [notices](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/third_party/web/NOTICE.txt) in sync.
The [binary release][binaries] contains the same two files as the package.
Binary tags identify the OpenSSL version and build revision independently
of the Dart package version.

## Licenses

The Dart package uses the [BSD 3-Clause License](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/LICENSE).
OpenSSL is distributed under the [Apache License 2.0](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/third_party/openssl/LICENSE.txt).
Include both licenses when distributing a binary that contains OpenSSL.
For web builds also include the [browser notices](https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/third_party/web/NOTICE.txt).

**OpenSSL** is a registered trademark of the OpenSSL Software Foundation.
This project is not affiliated with or endorsed by the **OpenSSL** Project.
