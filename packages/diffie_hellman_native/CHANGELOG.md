## 0.3.0

### Breaking changes

- The browser worker now uses protocol 4. It must match the app, even when using only X25519 or X448.
- Native builds that use `local_path` or a private mirror require the r3 binaries for all curves. The build rejects earlier files.

### Added

- OpenSSL 4.1.1 build `libcrypto-ecdh-4.1.1-r3` supports P-256 alongside X25519 and X448 on native platforms and in browsers.
- The browser worker supports `EcdhSession.deriveSharedSecret` for protocols that specify their own key derivation.

### Migration

- Upgrade to `diffie_hellman_native` 0.3.0 and `diffie_hellman` 4.0.0 together. Existing X25519 and X448 keys need no conversion.
- For browsers, reinstall `runtime.mjs` and `crypto.wasm` in a new directory and deploy both files with the updated app.
- For `local_path` or a private mirror, replace the files with the `libcrypto-ecdh-4.1.1-r3` binaries for your targets. The default download selects them automatically.

## 0.2.0

### Breaking changes

- keys: replace encrypted backups with app-stored private keys

## 0.1.1

### Changes

- native: move build helpers so pub.dev accepts the package

## 0.1.0

### Breaking changes

- native: remove `features`; use `enabled: false` to skip OpenSSL

### Added

- Provide the optional OpenSSL 4.1.1 code asset for X25519 and X448 in
  `diffie_hellman` 2.2.0. Use the main package for all public APIs.
- Verify and build the source archive on Android, iOS, Linux, macOS and Windows.
  Skip unsupported targets before reading or downloading the archive.
- Enable X25519 and X448 by default. Set
  `hooks.user_defines.diffie_hellman_native.enabled` to `false` to skip OpenSSL
  across the application, on native platforms, even when the dependency is
  transitive.
- Supply a matched WebAssembly module and worker for `EcdhSession`. Add the
  matching assets explicitly in Flutter web or copy them with
  `dart run diffie_hellman_native:web` in a Dart web app.
- Fetch one verified library per compatible native target by default.
  Select `build_mode: local` for offline use or `source` to compile OpenSSL.
  Verify the size and SHA-256 digest of prebuilt files, including cached
  downloads and copies from an HTTPS mirror.
- Distribute `libcrypto-<target>` binaries, the ECDH browser worker, the
  WebAssembly module and redistribution notices with checksums under
  `libcrypto-ecdh` release tags.
- Export only the versioned functions required by the Dart bindings.
