## 0.1.0

- Provide the optional OpenSSL 4.1.1 code asset for X25519 and X448 in
  `diffie_hellman` 2.2.0. Use the main package for all public APIs.
- Verify and build the source archive on Android, iOS, Linux, macOS and Windows.
  Skip unsupported targets before reading or downloading the archive.
- Select native families with `hooks.user_defines.diffie_hellman_native.features`.
  The default is `[ecdh]`. Use `[]` to skip OpenSSL across the application,
  on native platforms, even when the dependency is transitive.
- Supply a matched WebAssembly module and worker for `EcdhSession`. Add the
  matching assets explicitly in Flutter web or copy them with
  `dart run diffie_hellman_native:web` in a Dart web app.
- Select `build_mode: source`, `local` or `fetch` independently of features.
  Verify the size and SHA-256 digest of each prebuilt file, including cached
  downloads and copies from an HTTPS mirror. Compatible targets use
  `fetch` by default. Windows uses `source` until the DLLs are published.
- Distribute `libcrypto-<target>` binaries, the ECDH browser worker, the
  WebAssembly module and redistribution notices with checksums under
  `libcrypto-ecdh` release tags.
- Export only the versioned functions required by the Dart bindings.
