## 4.0.0

### Breaking changes

- Browser sessions use worker protocol 4. The updated app rejects older workers, even for X25519, X448 or finite-field sessions.
- Exhaustive switches on `EcdhCurve` or `EcdhEngine` must handle `EcdhCurve.p256` or `P256Engine` respectively.

### Added

- Use P-256 (secp256r1) with `EcdhSession` on native platforms and in browsers, or with `P256Engine` on native platforms.
- Call `deriveSharedSecret` on an engine or session for X25519, X448 or P-256 when a protocol specifies its own key derivation. For application keys, keep using `deriveKey` or `deriveDirectionalKeys`.
- Read `privateKeyLength`, `publicKeyLength` and `sharedSecretLength` separately. For P-256 these are 32, 65 and 32 bytes.

### Deprecated

- `EcdhCurve.keyLength` still returns the private key length. Use the property for the value you are handling.

### Migration

- For elliptic curves, upgrade to `diffie_hellman` 4.0.0 and `diffie_hellman_native` 0.3.0 together. Existing X25519 and X448 keys need no conversion.
- For browser sessions, reinstall the files you use in new directories and deploy them with the updated app: `dh.mjs` for finite fields, `runtime.mjs` and `crypto.wasm` for elliptic curves.

## 3.0.0

### Breaking changes

- keys: replace encrypted backups with app-stored private keys

## 2.2.0

### Added

- Use `DhSession` for background finite-field generation, pair import and
  derivation. Serve the standalone `DhWebAssets` worker in browsers with
  `dart run diffie_hellman:web`. It selects WebAssembly or JavaScript at
  startup. No optional package is required.
- Share typed session code through `KeyAgreementSession<PublicKey, Keys>`
  and `DirectionalKeys`. Both synchronous engine APIs remain available.
- Use `EcdhEngine.generate`, `X25519Engine` or `X448Engine` for elliptic-curve
  Diffie-Hellman. Add `diffie_hellman_native` to an application to enable
  these operations. The existing import and Dart 3.9 minimum stay the same.
- Check optional capabilities with `DhSession.supports(group)`,
  `EcdhSession.supports(curve)` or `EcdhEngine.supports(curve)`.
  `EcdhEngine.isAvailable` reports whether any curve is available
  synchronously. In browsers, use `EcdhSession` for both curves.
- Derive a single key or two directional keys. Exchange raw or RFC 8410
  public keys and optionally back up private keys in encrypted PKCS#8.
- Read and write public key formats and encrypted envelopes in pure Dart,
  including on the web.
- Use `EcdhSession` for asynchronous X25519 and X448 on native platforms
  and in browsers. Web apps explicitly select the matching worker and
  WebAssembly module with `EcdhWebAssets`. Existing engines stay synchronous.

## 2.1.0

### Added

- `deriveDirectionalKeys()` returns separate sending and receiving keys in
  `DhDirectionalKeys`. It checks the peer's public key and computes the shared
  secret once. Each key matches a `deriveKey()` call with the same salt,
  length and label for that direction.

## 2.0.0

### Upgrading from 1.x

Valid key pairs generated with the built-in groups can be migrated without
rotating keys. See the [migration guide](https://pub.dev/packages/diffie_hellman#upgrading-from-1x)
for storage, rollback and running old and new clients together.

- Read 1.x package exports with `DhPublicKey.fromLegacyPem()` and
  `DhPrivateKey.fromLegacyPem()`. Verify the pair using
  `DhPkcs3Engine.fromKeyPair()` before saving standard PEM.
- Preserve the public value and shared secret with valid peers when a 1.x
  private exponent needs reduction modulo the named subgroup order. This
  covers groups 22–24 in 1.1.3–1.4.0 and the 2048-bit default on groups
  1, 2, 5 and 14 in 1.1.0–1.1.2. The private number may change.
- Use `DhPublicKey.toLegacyPem()` only for peers still using the 1.x reader.
  Keep your protocol's existing secret encoding and derivation during rollout.

### Breaking changes

- `toPem()` and `fromPem()` use standard DER integers for key values. The
  old and new formats can represent different numbers under identical
  headers. Select the reader explicitly. Update hashes over serialized keys.
- Reject mismatched pairs, invalid peer public values, unsupported private
  lengths and malformed or oversized input. Custom groups require validated
  primes `p` and `q` and a generator in the subgroup. PKCS#3 export fails
  when it would lose the subgroup order.
- Generate private values for groups 22–24 below `q` with no fixed length.
  `DhParameter` is now final and equality includes `q`. Key equality uses
  values and parameters. `DhKeyPair.parameter` uses the private parameters.
- Update exhaustive switches over `DhGroup` for five new values. Overrides
  of `toPem()` must accept the optional `encoding` argument.

### Added

- `computeSharedSecretBytes()` for fixed-width input to a protocol's key
  derivation function and `deriveKey()` for HKDF-SHA256 key bytes. The latter
  rejects integers outside the byte range 0–255 in `salt` and `info`.
- `DhParameter.validated()`, subgroup orders for all named groups and the
  five RFC 7919 groups from `ffdhe2048` through `ffdhe8192`.
- X9.42 public and private key encoding with an explicit subgroup order.

### Performance

- Read and write large integers in blocks to reduce copying during key import,
  export and shared-secret conversion.
- Allocate the requested output length once when deriving keys with HKDF.

### Deprecated

- `computeSecretKey()` and `secretKey` expose the raw integer.
- Groups 1, 2, 5 and 22 remain available for compatibility.

### Fixed

- Redact private keys and pairs in logs and omit private input from errors.
- Store the last successful raw result for `secretKey`. Clear the reference
  before each new agreement, derivation or regeneration.
- Accept matching peers with different or absent private-length metadata.
- Read optional PKCS#8 attributes, X9.42 validation fields and PEM whitespace.
- Support non-byte-aligned random bit lengths and fixed-width integer output.

### Requirements

- Dart 3.9.0 or later in the 3.x series, unchanged from 1.4.0.
- Require `asn1lib` 1.6.9 or later in 1.x. Add `crypto` 3.0.8 or later in
  3.x for key derivation. Support `equatable` 2.0.7 through 3.x and update
  development dependencies.

## 1.4.0

- Bumped minimum Dart SDK version to 3.9.0.
- Updated dependencies.

## 1.3.0

- Bumped minimum Dart SDK version to 3.6.2.
- Updated dependencies.

## 1.2.0

- Bumped minimum Dart SDK version to 3.4.0.
- Updated dependencies.

## 1.1.6

- Updated dependencies.

## 1.1.5

- Updated package metadata and README.

## 1.1.4

- Updated package metadata and README.

## 1.1.3

### Breaking changes

- Replaced `DhGroup.getParameter()` with the `DhGroup.parameter` getter.
- Removed the `privateValueLength` argument from `DhPkcs3Engine.fromGroup()`.
- Renamed `DhParameter.length` to `DhParameter.l`.
- Changed `DhParameter.g` from `int` to `BigInt`.

### Added

- Added predefined values for `DhGroup` parameters.
- Added `DhPkcs3Engine.fromParameter()`.
- Added `DhParameter.copyWith()`.
- Added groups 22, 23, and 24.

## 1.1.0

### Breaking changes

- Added wrapper classes for public and private keys.
- Replaced `DhParameterSpec` with `DhParameter`.
- Updated `DhKeyPair` to use the new key wrappers.

### Added

- Added PEM serialization and deserialization for keys and parameters.
- Allowed null length in `DhParameter`.

## 1.0.0

### Breaking changes

- Removed the Flutter package dependency and moved to a Dart package.
- Bumped minimum Dart SDK version to 2.17.0.
- Added the `DhGroup` enum instead of accepting an integer group ID.
- Added `DhPkcs3Engine.fromKeyPair()`.
- Allowed key pair regeneration in `DhPkcs3Engine`.

## 0.1.2

- Changed private utility method `toBigInt()`.

## 0.1.1

- Updated pubspec.yaml.

## 0.1.0

- Removed PointyCastle dependency. The secure random generator now uses
  `Random.secure()` from `dart:math`.

## 0.0.3

- Added docs.

## 0.0.1

- Initial commit.
