# Diffie-Hellman for Dart and Flutter

Two peers exchange public keys and independently derive the same shared key
or separate keys for sending and receiving. This package supports both
finite-field (modular) and elliptic-curve Diffie-Hellman on Android, iOS,
Linux, macOS, Windows and the web.

> [!WARNING]
> **Protecting saved private keys is your responsibility.** This package creates
> and uses keys, but it neither encrypts nor stores them. If you don't need the
> same key again, use a new one for each exchange and don't save it. Otherwise
> keep it in the platform's protected storage, such as Keychain or Keystore,
> and never in plain files, app preferences or logs.
> See [where to keep keys](#single-use-or-long-lived-keys) and the
> [browser limitations](#known-limitations).
>
> Version **3.0.0** removed the password-protected backups of 2.2.0.
> See [what to use instead](#upgrading-from-220).

> **Elliptic-curve Diffie-Hellman (ECDH)**
>
> Use **[X25519, X448 or P-256](#elliptic-curves)** with the optional
> `diffie_hellman_native` package. Choose `EcdhSession` on any platform
> or `EcdhEngine` for synchronous native calls. Finite-field applications
> can continue using pure Dart.

**Upgrading from 1.x?** Version **2.0.0** changed how the package encodes
finite-field keys in text files (PEM). See how to [keep valid key pairs](#upgrading-from-1x)
and [work with 1.x peers](#running-1x-and-200-together).

[Installation](#installation) · [Engine or session?](#choosing-an-engine-or-a-session) ·
[Finite fields](#finite-field-diffie-hellman) · [Elliptic curves](#elliptic-curves) ·
[Saving keys](#single-use-or-long-lived-keys) · [Limitations](#known-limitations) ·
[Key formats](#key-formats)

## Installation

**Finite fields** · Dart 3.9 or later in the 3.x series. The main package
supports [16 named groups](#named-groups) and [custom groups](#custom-groups)
in pure Dart. It has no native build hook and needs no OpenSSL installation.

```yaml
dependencies:
  diffie_hellman: ^4.0.0
```

**Elliptic curves** · Dart 3.13 or later in the 3.x series. Add the optional
package to enable elliptic-curve agreement. It supplies OpenSSL as a
[verified native library](#native-build-options) or as
[WebAssembly for browsers][ecdh-web].

```yaml
dependencies:
  diffie_hellman: ^4.0.0
  diffie_hellman_native: ^0.3.0
```

After updating `pubspec.yaml`, run `dart pub get` or `flutter pub get`.
Both setups use a single import from the main package, `diffie_hellman.dart`.
If you already use these packages, see [upgrading from 3.0.0](#upgrading-from-300).

## Choosing an engine or a session

An **engine** computes the key synchronously with `engine.deriveKey(...)`.
A **session** manages one key pair in a background worker. Use
`await session.deriveKey(...)` to let the caller handle other events.
Both interfaces derive identical keys for the same inputs.

| Interface | Method | Browser |
| --- | --- | --- |
| `DhPkcs3Engine` | Finite fields | No extra files |
| `DhSession` | Finite fields | Requires [`dh.mjs`](#browser-setup-for-finite-fields) |
| `EcdhEngine` | X25519, X448, P-256 | Unavailable |
| `EcdhSession` | X25519, X448, P-256 | Requires [`runtime.mjs` and `crypto.wasm`][ecdh-web] |

All four interfaces work on supported native platforms. **In a browser,
only elliptic-curve agreement requires a session.** The main package alone
can read and write public keys everywhere.

### Which one to use

| Where your code runs | Finite fields | Elliptic curves |
| --- | --- | --- |
| Browser | `DhSession` | `EcdhSession` |
| Flutter app on mobile or desktop | `DhSession` | `EcdhSession` |
| Command-line tool | `DhPkcs3Engine` | `EcdhEngine` |
| Server | `DhSession`, or engines in your own isolates | `EcdhSession`, or engines in your own isolates |

### Recommended practices

- **Choose an engine** for a command-line tool or a Dart isolate you already
  manage. It avoids worker startup and message passing, but blocks the caller
  until the operation finishes. Adding `await` alone cannot move a synchronous
  calculation into the background.
- **Choose a session** for a Flutter user interface or code shared between
  native apps and browsers. A background Dart isolate or Web Worker keeps the
  interface responsive at the cost of startup and message passing. Sessions
  can share a worker and queue requests, so opening several sessions does not
  guarantee parallel execution.
- **Keep one session per key pair** for as long as your protocol allows.
  In a `finally` block, call `await session.dispose()` for either session or
  `engine.dispose()` for `EcdhEngine`. `DhPkcs3Engine` needs no disposal.
- **Decide whether to save the key pair** before you create it. A session
  never exports its private key. See [single-use or long-lived keys](#single-use-or-long-lived-keys).
- **Avoid the raw shared secret** unless your protocol requires it.
  Prefer `deriveKey` or `deriveDirectionalKeys` for application keys.

### Single-use or long-lived keys

- **Single-use keys** protect one exchange. Create them with `generate`, then
  dispose of them. If another key is stolen later, past exchanges stay
  protected. Choose these unless your protocol says otherwise.
- **Long-lived keys** give a user, server or device an identity that others
  already know. If the private key is stolen, past exchanges that relied only
  on that pair are exposed too. Many protocols combine both kinds.

To reuse a pair, follow the same three steps for either family.

| Step | Finite fields | Elliptic curves |
| --- | --- | --- |
| Create | `DhPkcs3Engine.fromGroup(group).generateKeyPair()` | `curve.generatePrivateKeyBytes()` |
| Save in protected storage | `toPem()` of both keys | The private bytes and `toPem()` of the public key |
| Reopen | [`DhSession.fromKeyPair`](#save-a-pair-and-reopen-it) | [`EcdhSession.fromPrivateKeyBytes`](#save-a-curve-key-and-reopen-it) |

**The package neither encrypts nor stores private keys. Your app must protect them.**

- **Mobile and desktop** — Use the platform's protected storage, such as
  Keychain on Apple systems or Keystore on Android. In Flutter, a package like
  [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage)
  gives access to it. Never use a plain file, app preferences or logs.
- **Server** — Use a secret manager or the operating system's credential store.
- **Browser** — Prefer single-use keys. See the [limitations](#known-limitations).

Reopening starts a new session with the same pair. The same two pairs, salt
and labels always produce the same key, so **agree on a fresh salt for every
conversation**.

### Known limitations

- **Browsers have no protected storage like a phone's.** A malicious script in
  your page can read or use whatever the page can. If you must save a key
  there, serve the app over HTTPS with a strict content security policy.
- **`DhPkcs3Engine` blocks the page while it works.** With `ffdhe3072`, one
  derivation can take a few tenths of a second in an app compiled to
  JavaScript. Use `DhSession` instead. Creating a finite-field pair to save
  still needs the engine and blocks once.
- **`EcdhEngine` is unavailable in browsers.** Use `EcdhSession`.
- **Dart cannot guarantee that a key is erased from memory.** This applies to
  all finite-field private keys and to any bytes you save or import. Curve keys
  created with `generate` stay inside OpenSSL until you dispose of them.
- **Finite-field calculations do not run in constant time.** Their duration
  may leak information about the key. On a server that reuses one key for
  a long time, prefer X25519 or X448.

### Checking availability

When the protocol requires a particular group or curve, open it directly
and handle any failure. Use `supports` to decide whether to offer an optional
choice. The check creates no key pair and cannot guarantee a later open.
Never silently switch algorithms if a required one is unavailable.

- `EcdhEngine.isAvailable` reports whether at least one curve works
  synchronously. `EcdhEngine.supports(curve)` checks a specific curve.
  Both return `false` in browsers.
- `await DhSession.supports(group)` checks that the worker can start or be
  reused and has secure randomness. All named groups share this check.
- `await EcdhSession.supports(curve)` checks that the native library supports
  the curve or that the browser worker can load it.

In browsers, pass [`DhWebAssets`](#browser-setup-for-finite-fields) or
[`EcdhWebAssets`][ecdh-web] as the `webAssets` argument to `supports`.
The check can load these files. Omitting them returns `false` in browsers,
and invalid addresses can throw `ArgumentError`. Omit this argument on
native platforms. Keep these checks out of widget builds and request loops.

### Using either session

- **[Finite fields](#finite-field-sessions)** — Open a session with
  `DhSession.generate` or `DhSession.fromKeyPair`. It uses `DhPublicKey`
  and returns `DhDirectionalKeys` for two-way communication.
- **[Elliptic curves](#asynchronous-sessions)** — Open an `EcdhSession` with
  `generate` or `fromPrivateKeyBytes`. It uses `EcdhPublicKey` and returns
  `EcdhDirectionalKeys` for two-way communication.

Both sessions extend `KeyAgreementSession<PublicKey, Keys>`. Exchange and
authenticate `publicKey`, then await `deriveKey` or `deriveDirectionalKeys`.
Both directional results implement `DirectionalKeys` with `send` and `receive`.
The [complete example][shared-session] uses one generic function for both
families.

### Before using a derived key

Both peers must agree on the group or curve, salt, labels and output length.
Authenticate the peer's public key and these parameters in your protocol.
Keep the private key local. Both families use the
[HKDF-SHA256 key derivation function](https://www.rfc-editor.org/rfc/rfc5869)
to turn the shared secret into application keys. Neither provides post-quantum
protection.

## Finite-field Diffie-Hellman

Each peer computes its [public key](https://www.rfc-editor.org/rfc/rfc2631#section-2.1)
as `g^x mod p`, where `x` is its private exponent.
The [group](#named-groups) supplies the generator `g` and the
prime modulus `p`. For example, `DhGroup.ffdhe3072` uses a 3072-bit prime.
Use the [engine](#derive-a-shared-key) for direct calls or a
[session](#finite-field-sessions) for background computation.

### Derive a shared key

Alice and Bob exchange public keys. Each uses their own private key and
the other's public key to derive the same 32-byte application key.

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

The engine checks that the public key belongs to the subgroup. In a network
protocol, also verify who sent the key, for example with a signature.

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
worker. Disposal releases references. Dart integers cannot be reliably erased.

### Save a pair and reopen it

If you need a [long-lived pair](#single-use-or-long-lived-keys), generate it
with the engine and save both keys before opening the session.

```dart
import 'package:diffie_hellman/diffie_hellman.dart';

({String publicPem, String privatePem}) createPair(DhGroup group) {
  final pair = DhPkcs3Engine.fromGroup(group).generateKeyPair();
  return (
    publicPem: pair.publicKey.toPem(),
    privatePem: pair.privateKey.toPem(),
  );
}

Future<DhSession> openPair(
  String publicPem,
  String privatePem, {
  DhWebAssets? webAssets,
}) => DhSession.fromKeyPair(
  DhKeyPair(
    publicKey: DhPublicKey.fromPem(publicPem),
    privateKey: DhPrivateKey.fromPem(privatePem),
  ),
  webAssets: webAssets,
);
```

**The private PEM is not encrypted.** Keep it in protected storage.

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

To skip the host's native build hooks in a mixed application, run this
command instead.

```sh
dart --packages=.dart_tool/package_config.json package:diffie_hellman/install_web.dart web/dh
```

For a page next to that directory, pass `Uri.base.resolve('dh/')` to
`DhWebAssets.fromBase`. For nested routes, resolve against the deployment base.

For Flutter, include only the web asset in your app's `pubspec.yaml`.

```yaml
flutter:
  assets:
    - path: packages/diffie_hellman/assets/dh.mjs
      platforms: [web]
```

In your web entry point, import `dart:ui_web` as `ui` and
`package:web/web.dart` as `web`. After binding initialization, call
`DhWebAssets.flutter` with `ui.assetManager.getAssetUrl` as the first argument
and `Uri.parse(web.document.baseURI)` as `base`. This also resolves
content-hashed names. Deploy the worker together with its matching client.
Allow same-origin module workers in your content security policy. Treat
the worker as trusted application code and never accept its URL from a peer.
For a source rebuild in the repository, run
`bash .github/scripts/dh-worker.sh --check` with Dart 3.14.5. This compiler
pin applies only to rebuilding the distributed file.

## Elliptic curves

Each peer uses a private number and a fixed point on the curve to compute
its public key. Choose the curve your protocol specifies. All three curves
derive a 32-byte application key by default. Raw lengths differ:

| Algorithm | Dart value | Private key | Public key | Shared secret |
| --- | --- | ---: | ---: | ---: |
| X25519 | `EcdhCurve.x25519` | 32 bytes | 32 bytes | 32 bytes |
| X448 | `EcdhCurve.x448` | 56 bytes | 56 bytes | 56 bytes |
| P-256 | `EcdhCurve.p256` | 32 bytes | 65 bytes | 32 bytes |

All curves work with either interface on [supported native targets][ecdh-targets].
In browsers, use `EcdhSession`. The package never switches to another curve
when the requested one is unavailable.

Try the [X25519 engine][ecdh-engine], [X448 session][ecdh-session] or
[saved P-256 identity][ecdh-persistence] example.

### Asynchronous sessions

Use `EcdhSession` for shared application code or a responsive interface.
The private key belongs to a background Dart isolate on native platforms and
a dedicated worker in a browser. Supply [`webAssets` for a browser][ecdh-web].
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

Await `fromPrivateKeyBytes` and `deriveDirectionalKeys` in the same way. Keep
sessions in their creating isolate. Disposal rejects new work and waits for
submitted requests. A stopped worker invalidates all its sessions. Start a
fresh authenticated exchange with a new session.

### Save a curve key and reopen it

For a [long-lived key](#single-use-or-long-lived-keys), create the private bytes
once and save them with the public key. At each launch, open the saved bytes
with a session, or with `EcdhEngine` on native platforms.

```dart
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

Future<({String publicPem, Uint8List privateBytes})> createKey(
  EcdhCurve curve, {
  EcdhWebAssets? webAssets,
}) async {
  final privateBytes = curve.generatePrivateKeyBytes();
  final session = await EcdhSession.fromPrivateKeyBytes(
    privateBytes,
    curve: curve,
    webAssets: webAssets,
  );
  try {
    return (publicPem: session.publicKey.toPem(), privateBytes: privateBytes);
  } finally {
    await session.dispose();
  }
}

Future<EcdhSession> openKey(
  String publicPem,
  Uint8List privateBytes, {
  EcdhWebAssets? webAssets,
}) async {
  final expected = EcdhPublicKey.fromPem(publicPem);
  final session = await EcdhSession.fromPrivateKeyBytes(
    privateBytes,
    curve: expected.curve,
    webAssets: webAssets,
  );
  if (session.publicKey != expected) {
    await session.dispose();
    throw StateError('The stored keys do not match');
  }
  return session;
}
```

**The private bytes are not encrypted.** Keep them in protected storage.
Damaged bytes can still be a valid private key, so always compare the
reopened public key with the saved one. If a saved key is missing, invalid
or does not match, never replace it automatically. Your peers would see a
different identity.
See the [runnable example][ecdh-persistence].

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

Create `local` with `EcdhEngine.generate(curve)`. For a fixed curve, use
`X25519Engine.generate()`, `X448Engine.generate()` or `P256Engine.generate()`.
Exchange `local.publicKey.bytes` and authenticate both the peer's public key and
the session parameters. Always call `local.dispose()` in a `finally` block.
Keep the engine in one isolate. Public keys remain usable after disposal.

### Curve key formats

- X25519 and X448 use [RFC 7748](https://www.rfc-editor.org/rfc/rfc7748)
  raw bytes. P-256 (secp256r1) uses a big-endian private scalar from 1 to
  the group order minus one. Its public key is an uncompressed point:
  `04 || X || Y`, with two 32-byte big-endian coordinates.
- Public keys support binary DER (`toDer`, `fromDer`) and text PEM
  (`toPem`, `fromPem`). These use [RFC 8410](https://www.rfc-editor.org/rfc/rfc8410)
  for X25519 and X448, and [RFC 5480](https://www.rfc-editor.org/rfc/rfc5480)
  with a named curve for P-256. Parsing checks the encoding. OpenSSL checks
  the peer point during agreement.
- The [directional key example](#separate-keys-for-sending-and-receiving)
  also applies to ECDH. Its public key is always present. For interoperability,
  the HKDF context is both raw public keys in ascending byte order followed by
  the label. The label limit is 960 bytes for X25519, 912 for X448 and
  894 for P-256.
- Generated private keys stay in OpenSSL. To import a
  key you already own, pass the bytes and curve to `fromPrivateKeyBytes`.
  Protect and erase the caller's copy separately.

### Protocols with their own key derivation

Only if a protocol specifies how to process the raw secret, use
`engine.deriveSharedSecret(peer)` or `await session.deriveSharedSecret(peer)`.
For example, [Web Push](https://www.rfc-editor.org/rfc/rfc8291#section-3.4)
uses the 32-byte P-256 result as `ecdh_secret`, **not** as an encryption key.
You still need to implement the protocol's key derivation and message format.
Authenticate the peer and erase the returned bytes after use. With `deriveKey`
and `deriveDirectionalKeys` the raw secret never leaves OpenSSL.

### Native build options

The build downloads and verifies one
[OpenSSL library](https://github.com/Xeertz-Org/diffie_hellman/releases/tag/libcrypto-ecdh-4.1.1-r3)
per compatible native target. The app needs no runtime download.
To change how the build obtains OpenSSL, set [`build_mode`][ecdh-build]
in the native package's build hook settings. Use `local` with `local_path`
for offline builds, `source` to compile OpenSSL or `fetch` with
`release_base_url` for an HTTPS mirror.

For command-line apps, use `dart build cli` and ship the entire bundle.
Flutter packages the library with the app.

Native builds enable elliptic curves by default. To skip native OpenSSL in a
browser-only app or when a dependency brings it in unused, add this to the
app's `pubspec.yaml` (the workspace root for a Pub workspace) and rebuild.

```yaml
hooks:
  user_defines:
    diffie_hellman_native:
      enabled: false
```

This disables native OpenSSL for the whole app. Browser assets are selected
separately. The package still requires Dart 3.13 or later. When disabling the
library in an existing Flutter macOS build, run `flutter clean` before
`flutter pub get` to remove the old framework.

## Upgrading from 3.0.0

- For elliptic curves, update `diffie_hellman` to `^4.0.0` and
  `diffie_hellman_native` to `^0.3.0` together. P-256 requires the new
  OpenSSL build (`libcrypto-ecdh-4.1.1-r3`). If you use `local_path` or a
  private mirror, update the binaries even for X25519 and X448. The default
  download selects r3 automatically. Existing keys do not need conversion.
- For browser sessions, install the workers you use into new directories
  and deploy them with the updated app. The message protocol changed for
  **all** sessions, including X25519, X448 and finite fields. Mixing versions
  causes `UnsupportedError`. See [finite fields](#browser-setup-for-finite-fields)
  and [elliptic curves][ecdh-web].
- Handle `EcdhCurve.p256` and `P256Engine` in exhaustive switches.
  Replace `keyLength` with `privateKeyLength`, `publicKeyLength` or
  `sharedSecretLength` as appropriate.

## Upgrading from 2.2.0

Version **3.0.0** uses [one pattern](#single-use-or-long-lived-keys) to save keys
in both families. The package no longer encrypts private keys with a password.

- Finite-field code and saved keys stay the same.
- If you use X25519 or X448, update `diffie_hellman_native` to `^0.2.0` too.
- In browsers, install the web files into a new directory and deploy them with
  your app. The installer never overwrites existing files, and the package
  rejects files from an earlier version.

| Removed | Use instead |
| --- | --- |
| `exportable`, `isExportable`, `exportEncryptedPrivateKey` | `curve.generatePrivateKeyBytes()` before opening the key |
| `fromEncryptedPrivateKey` | `fromPrivateKeyBytes` |
| `EcdhEncryptedPrivateKey` | Your app's protected storage |

If you made an encrypted backup with a text password, OpenSSL 3 or later can
extract the private bytes. They are the last 32 for X25519 or 56 for X448.

```sh
(umask 077 && openssl pkcs8 -in backup.pem -outform DER | tail -c 32 > private.key)
```

For any other password, first export the key again with 2.2.0. The new file is
**not encrypted**. Move its bytes to protected storage, then delete it.

## Upgrading from 1.x

Version **2.0.0** introduced standard integer encoding for finite-field keys
in PEM files. Keys already saved in this format need no further conversion.
Adding elliptic-curve support does not change your existing group or keys.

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

For elliptic curves, see [protocols with their own key derivation](#protocols-with-their-own-key-derivation).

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

- **PKCS#3** is the default for `toPem()`. It stores the modulus `p`,
  generator `g` and optional private length `l`.
- **X9.42** stores `p`, `g` and the subgroup order `q`, omitting `l`.
  Use `toPem(encoding: DhKeyEncoding.x942)`.

Standalone `DH PARAMETERS` uses PKCS#3. Export fails if it would lose a custom
`q`. Readers accept up to 16 KiB of PEM and 8192-bit integers. PKCS#8 version 0
private-key attributes and X9.42 validation fields are read but omitted on export.

## Named groups

For new protocols, prefer `DhGroup.ffdhe3072` or stronger where practical.
Groups 1, 2, 5 and 22 are deprecated. Keep 23 and 24 for compatibility only.

Each row lists the `DhGroup` value, its defining standard (RFC), the bit
lengths of the prime `p` and private exponent `x`, and the estimated
security strength in bits (Est.). For groups 22–24 the exponent must be
below the subgroup order `q`. Parentheses show the bit length of `q`.

| Group | RFC | `p` | `x` | Est. |
| --- | --- | ---: | ---: | ---: |
| `g1` | 2409 | 768 | 160 | <80 |
| `g2` | 2409 | 1024 | 160 | 80 |
| `g5` | 3526 | 1536 | 240 | <112 |
| `g14` | 3526 | 2048 | 320 | 112 |
| `g15` | 3526 | 3072 | 384 | 128 |
| `g16` | 3526 | 4096 | 480 | 152 |
| `g17` | 3526 | 6144 | 512 | 176 |
| `g18` | 3526 | 8192 | 640 | 200 |
| `g22` | 5114 | 1024 | < `q` (160) | 80 |
| `g23` | 5114 | 2048 | < `q` (224) | 112 |
| `g24` | 5114 | 2048 | < `q` (256) | 112 |
| `ffdhe2048` | 7919 | 2048 | 225 | 103 |
| `ffdhe3072` | 7919 | 3072 | 275 | 125 |
| `ffdhe4096` | 7919 | 4096 | 325 | 150 |
| `ffdhe6144` | 7919 | 6144 | 375 | 175 |
| `ffdhe8192` | 7919 | 8192 | 400 | 192 |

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

[shared-session]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/example/session.dart
[ecdh-engine]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/example.dart
[ecdh-session]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/session.dart
[ecdh-web]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/README.md#browser-setup
[ecdh-persistence]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/example/persistence.dart
[ecdh-targets]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/README.md#use-local-binaries
[ecdh-build]: https://github.com/Xeertz-Org/diffie_hellman/blob/master/packages/diffie_hellman_native/README.md#choose-how-to-obtain-openssl
