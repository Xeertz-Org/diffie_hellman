# Diffie-Hellman for Dart

Use [16 named finite-field groups](#named-groups) in pure Dart or add the
optional OpenSSL package for [X25519 and X448](#x25519-and-x448) on native
platforms and [in browsers](#asynchronous-sessions). Both families
derive one application key or separate keys for sending and receiving with
HKDF-SHA256. Both implement classical Diffie-Hellman and provide no
post-quantum protection.

> **On the web**, finite-field agreement works with either `DhPkcs3Engine`
> or `DhSession`. X25519 and X448 require `EcdhSession`. See
> [when to choose an engine or a session](#choosing-an-engine-or-a-session).

> **Upgrading from 1.x?** The PEM format changed in 2.0.0. You can
> [keep your key pair](#upgrading-from-1x) and
> [work with 1.x clients](#running-1x-and-200-together).

## Installation

For finite-field Diffie-Hellman, add only `diffie_hellman`. It supports Dart
3.9 and later in the 3.x series, including web builds. It has no native
build hook and does not download, compile or load OpenSSL.

```yaml
dependencies:
  diffie_hellman: ^2.2.0
```

For elliptic-curve Diffie-Hellman (ECDH), add the optional package to the
application too. Use Dart 3.13 or later in the 3.x series. The
[native package](https://pub.dev/packages/diffie_hellman_native#choose-how-to-obtain-openssl)
can compile OpenSSL or bundle a verified prebuilt library. Web apps use
the [browser files](https://pub.dev/packages/diffie_hellman_native#browser-setup)
included in the optional package.

```yaml
dependencies:
  diffie_hellman: ^2.2.0
  diffie_hellman_native: ^0.1.0
```

Run `dart pub get` or `flutter pub get`. In either case, import just
`package:diffie_hellman/diffie_hellman.dart`.

Native builds enable both curves by default. To skip the native library in
a browser-only app or when a dependency brings it in unused, put this in the
app's `pubspec.yaml` (the workspace root for a Pub workspace) and rebuild.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      features: []
```

This disables native OpenSSL for the whole app. Browser assets are selected
separately. The package still requires Dart 3.13 or later. Use `features: [ecdh]`
to explicitly enable X25519 and X448 together. When disabling the library
in an existing Flutter macOS build, run `flutter clean` before `flutter pub get`
to remove the old framework.

On compatible native targets the build downloads and verifies one
[OpenSSL library](https://github.com/Xeertz-Org/diffie_hellman/releases/tag/libcrypto-ecdh-4.1.1-r1)
per target. The app needs no runtime download. To change how the build
obtains the library, set `build_mode` under the same settings. Use `local`
with `local_path` for offline builds, `source` to compile OpenSSL or
`fetch` with `release_base_url` for an HTTPS mirror.

## Choosing an engine or a session

The same algorithm, keys, salt, labels and output length give the same
derived bytes through either interface. The difference is where the work
runs and who owns the key pair.

| Key agreement | Android, iOS, Linux, macOS, Windows | Browser |
| --- | --- | --- |
| Finite fields, synchronous | `DhPkcs3Engine` | `DhPkcs3Engine`, no extra files |
| Finite fields, asynchronous | `DhSession` | `DhSession` with [`dh.mjs`](#browser-setup-for-finite-fields) |
| X25519 and X448, synchronous | `EcdhEngine` | Unavailable |
| X25519 and X448, asynchronous | `EcdhSession` | `EcdhSession` with [the worker and WebAssembly module](https://pub.dev/packages/diffie_hellman_native#browser-setup) |

Both elliptic-curve rows require `diffie_hellman_native` on a
[supported target](https://pub.dev/packages/diffie_hellman_native#use-local-binaries).
Reading and writing public keys and encrypted envelopes works everywhere
with the main package alone.

### Recommended practices

- **Use an engine** for a command-line tool or an isolate you already
  manage when blocking is acceptable. A call to `engine.deriveKey(...)`
  computes the result on the caller, avoiding worker startup and messages.
- **Use a session** on a user interface, for expensive password operations
  or for shared native and web code. `await session.deriveKey(...)` lets the
  caller handle other events while a Dart isolate or Web Worker computes.
  Adding `await` to a synchronous call does not move it off the caller.
- **Keep one session per local key pair** for as long as the protocol permits.
  Sessions in the same isolate, family and configuration share a worker
  and queue requests. Opening more sessions does not guarantee parallelism.
  Always `await session.dispose()` in `finally`. For `EcdhEngine`, call
  `engine.dispose()` synchronously. `DhPkcs3Engine` needs no disposal.
- **Choose the key format first** if a protocol needs persistence or raw
  output. Only `DhPkcs3Engine` exposes the raw finite-field shared secret.
  X25519 and X448 offer derived keys and optional encrypted private backups.

### Checking availability

When the protocol requires a particular group or curve, open it directly
and handle any failure. Use `supports` to decide whether to offer an optional
choice. The check creates no key pair and cannot guarantee a later open.
Never silently switch algorithms if a required one is unavailable.

| Check | What it tells you |
| --- | --- |
| `EcdhEngine.isAvailable` | At least one curve is available for synchronous native calls. |
| `EcdhEngine.supports(curve)` | That specific curve is available synchronously. Both engine checks return false in browsers. |
| `await DhSession.supports(group, webAssets: dhFiles)` | The modular worker can start or be reused and has secure randomness. All named groups share this check. |
| `await EcdhSession.supports(curve, webAssets: ecFiles)` | The native library supports this curve, or the browser worker can load it. |

Omit `webAssets` on native platforms. In browsers the two session checks
can load the supplied files. With no files they return false, and invalid
asset addresses can throw `ArgumentError`. Keep these checks out of widget
build methods and request loops. A positive result says nothing about
the suitability of a group for a protocol or the identity of the peer.

### Using either session

| Operation | Finite fields | Elliptic curves |
| --- | --- | --- |
| Generate a pair | `await DhSession.generate(group, webAssets: dhFiles)` | `await EcdhSession.generate(curve, webAssets: ecFiles)` |
| Import | `DhSession.fromKeyPair` | `EcdhSession.fromPrivateKeyBytes`, `EcdhSession.fromEncryptedPrivateKey` |
| Public key | `DhPublicKey` | `EcdhPublicKey` |
| Directional result | `DhDirectionalKeys` | `EcdhDirectionalKeys` |

Both sessions extend `KeyAgreementSession<PublicKey, Keys>`. Exchange and
authenticate `publicKey`, then await `deriveKey` or `deriveDirectionalKeys`.
Both directional results implement `DirectionalKeys` with `send` and `receive`.
The [complete example](https://github.com/Xeertz-Org/diffie_hellman/blob/master/example/session.dart) uses one generic function for
either family. Each protocol must agree on one group or curve and its
derivation context.

### Finite-field sessions

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Future<Uint8List> agreeModular(
  DhGroup group,
  Future<DhPublicKey> Function(DhPublicKey) exchangeAndAuthenticate,
  Uint8List sessionSalt, {
  DhWebAssets? webAssets,
}) async {
  final local = await DhSession.generate(group, webAssets: webAssets);
  try {
    final peer = await exchangeAndAuthenticate(local.publicKey);
    return await local.deriveKey(
      peer,
      salt: sessionSalt,
      info: utf8.encode('example/v1/session'),
    );
  } finally {
    await local.dispose();
  }
}
```

Use `DhSession.fromParameter` to validate a trusted custom group in the
worker. For persistence, manage the original pair separately and use
`DhSession.fromKeyPair`. A generated session exposes no private exponent.
Disposal releases references. Dart integers cannot be reliably erased.

### Browser setup for finite fields

The synchronous engine needs no web files. For `DhSession`, serve the
packaged worker from your application's own origin in a secure context.
The single file contains two builds of the same Dart code. It uses
WebAssembly with garbage collection (WasmGC) when supported and JavaScript
when WebAssembly is unavailable or blocked by the browser's script policy.
The choice is made once at startup, before keys are created. No extra files
or OpenSSL are required. In browsers, opening either session without
explicit assets throws `UnsupportedError`.

For Dart web, copy the worker into a new directory and serve it as JavaScript.

```sh
dart run diffie_hellman:web web/dh
```

To skip the host's native build hooks in a mixed application, use
`dart --packages=.dart_tool/package_config.json package:diffie_hellman/install_web.dart web/dh`.
Pass `DhWebAssets.fromBase(Uri.base.resolve('dh/'))` for a page next to that
directory. For nested routes, resolve against the deployment base.

For Flutter, include only the web asset in your app's `pubspec.yaml`.

```yaml
flutter:
  assets:
    - path: packages/diffie_hellman/assets/dh.mjs
      platforms: [web]
```

After binding initialization, pass `DhWebAssets.flutter(ui.assetManager.getAssetUrl,
base: Uri.parse(web.document.baseURI))` in your web entry point, using
`dart:ui_web` as `ui` and `package:web/web.dart` as `web`. This also resolves
content-hashed names. Deploy the worker together with its matching client.
Allow same-origin module workers in your content security policy. Treat
the worker as trusted application code and never accept its URL from a peer.
For a source rebuild in the repository, run
`bash .github/scripts/dh-worker.sh --check` with Dart 3.14.5. This compiler
pin applies only to rebuilding the distributed file.

## Derive a shared key

Alice and Bob exchange public keys. Each uses their own private key to
derive the same 32-byte key.

```dart
import 'dart:convert';

import 'package:diffie_hellman/diffie_hellman.dart';

void main() {
  final alice = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072)..generateKeyPair();
  final bob = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072)..generateKeyPair();

  final salt = utf8.encode('example-session-salt');
  final info = utf8.encode('chat/v1 alice to bob');

  final aliceKey = alice.deriveKey(bob.publicKey!, salt: salt, info: info);
  final bobKey = bob.deriveKey(alice.publicKey!, salt: salt, info: info);

  print(base64Encode(aliceKey) == base64Encode(bobKey)); // true
}
```

The engine checks subgroup membership. To verify who sent the public key,
authenticate it with a signature or certificate.

The example uses a fixed `salt`. In your app, agree on a salt for each session.
Use `info` to identify the protocol, key purpose and roles. Both sides need
identical bytes (0–255), so use the same text encoding, such as UTF-8.

### Separate keys for sending and receiving

Use `deriveKey()` for a single key. If your protocol needs a key for each
direction, `deriveDirectionalKeys()` computes the shared secret once per peer.
The keys match two calls to `deriveKey()` with each direction's label as `info`.

Choose two different, non-empty labels. The label for messages from Alice to
Bob is Alice's `sendInfo` and Bob's `receiveInfo`. Both peers use the same
`salt` and `length` (32 bytes per key by default).

In `main()` above, keep the setup through `final salt` and replace the rest
of the function body with this code.

```dart
final toBob = utf8.encode('chat/v1 alice to bob');
final toAlice = utf8.encode('chat/v1 bob to alice');

final aliceKeys = alice.deriveDirectionalKeys(
  bob.publicKey!,
  salt: salt,
  sendInfo: toBob,
  receiveInfo: toAlice,
);
final bobKeys = bob.deriveDirectionalKeys(
  alice.publicKey!,
  salt: salt,
  sendInfo: toAlice,
  receiveInfo: toBob,
);

print(base64Encode(aliceKeys.send) == base64Encode(bobKeys.receive)); // true
print(base64Encode(bobKeys.send) == base64Encode(aliceKeys.receive)); // true
```

## X25519 and X448

Select the curve required by your protocol. Both interfaces use the same
public keys, derivation and encrypted backups. Neither switches algorithms
when a curve is unavailable.

### Asynchronous sessions

Use `EcdhSession` for shared application code or to keep password operations
off the main thread. The private key belongs to a background Dart isolate
on native platforms and a dedicated worker in a browser. Supply
[`webAssets` for a browser](https://pub.dev/packages/diffie_hellman_native#browser-setup).
Omit them on native platforms.

```dart
import 'dart:convert';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Future<Uint8List> agreeAsync(
  EcdhCurve curve,
  Future<EcdhPublicKey> Function(EcdhPublicKey) exchangeAndAuthenticate,
  Uint8List sessionSalt, {
  EcdhWebAssets? webAssets,
}) async {
  final local = await EcdhSession.generate(curve, webAssets: webAssets);
  try {
    final peer = await exchangeAndAuthenticate(local.publicKey);
    return await local.deriveKey(
      peer,
      salt: sessionSalt,
      info: utf8.encode('example/v1/session'),
    );
  } finally {
    await local.dispose();
  }
}
```

Await `fromPrivateKeyBytes`, `fromEncryptedPrivateKey`, `deriveDirectionalKeys`
and `exportEncryptedPrivateKey` in the same way. Keep sessions in their
creating isolate. Disposal rejects new work and waits for submitted requests.
A stopped worker invalidates all its sessions. Start a fresh authenticated
exchange or restore a trusted backup.

### Synchronous native engines

`EcdhEngine.isAvailable` reports whether a native build supports any curve.
Use `EcdhEngine.supports(curve)` to check a particular curve. In browser
applications these checks return false. Creating an unavailable engine
throws `UnsupportedError`.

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

Create `local` with `EcdhEngine.generate(curve)`, where `curve` is
`EcdhCurve.x25519` or `EcdhCurve.x448`. For a fixed curve, use
`X25519Engine.generate()` or `X448Engine.generate()`. Exchange
`local.publicKey.bytes` and authenticate both the peer's public key and
the session parameters. Always call `local.dispose()` in a `finally` block.
Keep the engine in one isolate. Public keys remain usable after disposal.

- Raw [RFC 7748](https://www.rfc-editor.org/rfc/rfc7748) keys are 32 bytes
  for X25519 and 56 for X448. Public keys also support
  [RFC 8410](https://www.rfc-editor.org/rfc/rfc8410) binary DER
  (`toDer`, `fromDer`) and text PEM (`toPem`, `fromPem`).
- The [directional key example](#separate-keys-for-sending-and-receiving)
  also applies to ECDH. Its public key is always present. For interoperability,
  the HKDF context is both raw public keys in ascending byte order followed by
  the label. The label limit is 960 bytes for X25519 and 912 for X448.
- Generated private keys and the raw shared secret stay in native memory.
  Use `EcdhEngine.fromPrivateKeyBytes(bytes, curve: curve)` for a key you
  already own. Protect and erase the caller's copy separately.
- Private key export is disabled by default. For persistent identities, set
  `exportable: true`, then use `exportEncryptedPrivateKey(password: password)`.
  Store the encrypted PKCS#8 file with integrity protection and the password
  separately. Restore with `EcdhEngine.fromEncryptedPrivateKey` and a trusted
  **local** public key. See the [backup profile and example](https://pub.dev/packages/diffie_hellman_native#optional-encrypted-backups)
  before storing keys. Password operations on `EcdhEngine` block the caller.
- For command-line apps with native assets, use `dart build cli` and ship the
  entire bundle. Flutter packages the library with the app.

## Upgrading from 1.x

Use `fromLegacyPem()` for 1.1.0–1.4.0 exports and `fromPem()` for standard PEM.
The headers are identical, and both readers can decode the same bytes as
**different numbers**. Check the version recorded by your app or authenticated
protocol. Never fall back to the other reader.

### Restore a 1.4.0 key pair

You can reuse valid pairs from all built-in groups. Keep a protected backup
until you no longer need to roll back.

```dart
import 'package:diffie_hellman/diffie_hellman.dart';

DhPkcs3Engine restorePair(String publicPem, String privatePem) {
  final pair = DhKeyPair(
    publicKey: DhPublicKey.fromLegacyPem(publicPem),
    privateKey: DhPrivateKey.fromLegacyPem(privatePem),
  );
  return DhPkcs3Engine.fromKeyPair(pair);
}
```

1. Call `restorePair` with the saved keys. It checks the private exponent's
   range and declared length, then verifies that the keys match. The engine
   is ready to use. Calling `generateKeyPair()` would replace the pair.
2. Save `engine.publicKey!.toPem()` and `engine.privateKey!.toPem()` in a new,
   protected record marked as standard PEM. Private PEM is unencrypted.
3. Reload with `fromPem()` and verify with `fromKeyPair()` before switching.
   If verification fails, keep the originals and check the format, group
   and pair. Don't regenerate keys automatically.

The public value and shared secret stay the same for valid peers in the
subgroup. The private exponent and PEM text can change. If you hash the
PEM to identify keys, plan for new fingerprints.

For groups 22–24 and the early 2048-bit setting on groups 1, 2, 5 and 14,
`fromLegacyPem()` reduces oversized exponents modulo the subgroup order `q`
and rejects results of 0 or 1.

### Keys saved as integers in 1.0.0

Rebuild `DhPublicKey` and `DhPrivateKey` with the original group and verify
the pair with `fromKeyPair()`. Use `group.parameter.copyWith(clearL: true)`
if the old length applied only to generation.

### Running 1.x and 2.0.0 together

Read a 1.x public key with `DhPublicKey.fromLegacyPem(peerPem)` and send
`engine.publicKey!.toLegacyPem()` until both peers support standard PEM.
Never send your private key.

Keep the group, authentication, integer representation, secret encoding and
key derivation unchanged. Coordinate any protocol changes separately.

## Shared secrets

The finite-field engine `DhPkcs3Engine` offers these methods.

- `deriveKey()` derives a symmetric key with HKDF-SHA256.
- [`deriveDirectionalKeys()`](#separate-keys-for-sending-and-receiving) derives
  a sending key and a receiving key from the same shared secret.
- `computeSharedSecretBytes()` returns the raw secret padded to the modulus width.
- `computeSecretKey()` (deprecated) returns the raw integer. It's the only
  method that stores it in `secretKey`. The next agreement, derivation or
  key generation clears that reference.

Dart doesn't guarantee constant-time arithmetic or secure erasure from memory.

## Key formats

Standard PEM wraps Base64 data in headers. For finite-field keys, both public
and private values are encoded as positive DER integers.

| Parameter format | Fields | Export |
| --- | --- | --- |
| PKCS#3 (default) | Modulus `p`, generator `g`, optional private length `l` | `toPem()` |
| X9.42 | `p`, `g`, subgroup order `q`, no `l` | `toPem(encoding: DhKeyEncoding.x942)` |

Standalone `DH PARAMETERS` uses PKCS#3. Export fails if it would lose a custom
`q`. Readers accept up to 16 KiB of PEM and 8192-bit integers. PKCS#8 version 0
private-key attributes and X9.42 validation fields are read but omitted on export.

## Named groups

For new protocols, prefer `DhGroup.ffdhe3072` or stronger where practical.
Groups 1, 2, 5 and 22 are deprecated. Keep 23 and 24 for compatibility only.

| `DhGroup` | Standard | Modulus bits | Private bits | Approx. strength in bits |
| --- | --- | ---: | ---: | ---: |
| `g1` | RFC 2409 | 768 | 160 | <80 |
| `g2` | RFC 2409 | 1024 | 160 | 80 |
| `g5` | RFC 3526 | 1536 | 240 | <112 |
| `g14` | RFC 3526 | 2048 | 320 | 112 |
| `g15` | RFC 3526 | 3072 | 384 | 128 |
| `g16` | RFC 3526 | 4096 | 480 | 152 |
| `g17` | RFC 3526 | 6144 | 512 | 176 |
| `g18` | RFC 3526 | 8192 | 640 | 200 |
| `g22` | RFC 5114 | 1024 | below 160-bit `q` | 80 |
| `g23` | RFC 5114 | 2048 | below 224-bit `q` | 112 |
| `g24` | RFC 5114 | 2048 | below 256-bit `q` | 112 |
| `ffdhe2048` | RFC 7919 | 2048 | 225 | 103 |
| `ffdhe3072` | RFC 7919 | 3072 | 275 | 125 |
| `ffdhe4096` | RFC 7919 | 4096 | 325 | 150 |
| `ffdhe6144` | RFC 7919 | 6144 | 375 | 175 |
| `ffdhe8192` | RFC 7919 | 8192 | 400 | 192 |

RFC 7919 gives the strength estimates for the last five rows (TLS identifiers
256–260, in order). The others are approximate. Private length alone doesn't
determine strength.

The engine recognizes `p` and `g`, recovers missing `q` and rejects peers
outside the subgroup. Peers may omit `l` or use different lengths.
RFC 5114 groups sample from 2 through `q − 1` by default.

## Custom groups

Get `p` (2048–8192 bits), `g` and `q` (at least 224 bits) from a trusted source.
Recover `q` independently for 1.x keys. Validate once with
`DhParameter.validated()` and reuse the result.

The factory and engine check that `q` divides `p − 1` and `g` belongs to the
subgroup. Each primality test on `p` and `q` uses 64 Miller–Rabin rounds with
independent, securely sampled bases.

An explicit `l` must meet the group's minimum (224 bits for custom groups)
and leave enough distinct exponents below `q`.

## References

- [PKCS #3](https://www.teletrust.de/fileadmin/files/oid/oid_pkcs-3v1-4.pdf) and
  [Diffie-Hellman agreement and public key validation](https://www.rfc-editor.org/rfc/rfc2631.html#section-2.1)
- Named groups in [RFC 2409](https://www.rfc-editor.org/rfc/rfc2409),
  [RFC 3526](https://www.rfc-editor.org/rfc/rfc3526),
  [RFC 5114](https://www.rfc-editor.org/rfc/rfc5114) and
  [RFC 7919](https://www.rfc-editor.org/rfc/rfc7919)
- NIST guidance on [key establishment](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-56Ar3.pdf)
  and [key management](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-57pt1r5.pdf)

## Licenses

The package uses the [BSD 3-Clause License](https://github.com/Xeertz-Org/diffie_hellman/blob/master/LICENSE). The bindings generated
from OpenSSL headers carry the [Apache License 2.0](https://github.com/Xeertz-Org/diffie_hellman/blob/master/third_party/openssl/LICENSE.txt).
The finite-field web worker includes [Dart distribution notices](https://github.com/Xeertz-Org/diffie_hellman/blob/master/third_party/web/NOTICE.txt).
Include the relevant notices when distributing your application.

[API documentation](https://pub.dev/documentation/diffie_hellman/latest/) ·
[Changelog and breaking changes](https://pub.dev/packages/diffie_hellman/changelog) ·
[Bugs and feature requests](https://github.com/Xeertz-Org/diffie_hellman/issues)
