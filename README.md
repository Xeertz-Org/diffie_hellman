# Dart Diffie-Hellman

Classical finite-field Diffie-Hellman key agreement in pure Dart. Includes
16 named groups, public and private key import and export, and key derivation
with HKDF-SHA256. This package does not provide post-quantum protection.

**Upgrading from 1.x?** You can keep valid key pairs generated with the built-in
groups. The PEM key format changed in 2.0.0. Follow the [migration guide](#upgrading-from-1x)
before reading existing keys or exchanging them with an older app.

## Installation

Requires Dart 3.9 or later in the 3.x series. In `pubspec.yaml`, set the
dependency explicitly when upgrading from a 1.x constraint.

```yaml
dependencies:
  diffie_hellman: ^2.0.0
```

Run `dart pub get`. See the [API documentation](https://pub.dev/documentation/diffie_hellman/latest/)
and the [changelog](https://pub.dev/packages/diffie_hellman/changelog).

## Upgrading from 1.x

### Choose the key format

| Source or destination | Read in 2.0.0 | Write in 2.0.0 |
| --- | --- | --- |
| Keys exported by 1.1.0–1.4.0 | `fromLegacyPem()` | `toLegacyPem()` for public keys only |
| Standard keys, including 2.0.0 output | `fromPem()` | `toPem()` |
| Integers saved by a 1.0.0 app | Wrap the values with their original group | `toPem()` after verification |

Use the version recorded by your app or authenticated protocol. Both formats
use the same PEM headers. Some byte sequences decode successfully to **different
numbers** in the two formats, so never guess the format or retry another
reader on failure.

### Restore a 1.4.0 key pair

The same steps work for the earlier 1.x PEM exporters with their default
groups. Keep a protected copy of the original pair until the upgrade and
rollback window are complete.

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

1. Call `restorePair` with the saved strings. It verifies that the keys match.
   The engine is ready for use. Calling `generateKeyPair()` would replace them.
2. Save `engine.publicKey!.toPem()` and `engine.privateKey!.toPem()` in a new
   record marked as standard. Private PEM is unencrypted. Use protected storage.
3. Reload both with `fromPem()` and verify with `fromKeyPair()` before switching
   records. If verification fails, keep the originals and check the format,
   group and pair. Avoid automatically generating replacement keys.

**What stays the same?** The public number and shared secret with a valid peer
in the same subgroup. Some 1.x private exponents exceed the subgroup range.
For groups 22–24 and the early 2048-bit exponent setting on groups 1, 2, 5
and 14, the legacy reader reduces such an exponent modulo the known subgroup
order `q`. It rejects results of 0 or 1. The private number and serialized
bytes can change. If your app identifies keys by a hash of the PEM text,
plan for the new encoding before changing that identifier.

### Running 1.x and 2.0.0 together

- Keep the same group, peer authentication, secret encoding and key derivation
  on both ends. The 2.0.0 side can read the old public key with
  `DhPublicKey.fromLegacyPem(peerPem)` and send `engine.publicKey!.toLegacyPem()`
  to a 1.x PEM reader. Switch both directions to standard PEM when both ends
  support it. Never send the private key.
- If the protocol already exchanges integers, keep the existing representation.
  The deprecated `computeSecretKey()` still returns the raw integer for valid
  peers. `computeSharedSecretBytes()` pads it to the modulus width, and
  `deriveKey()` produces different bytes. Coordinate any protocol change
  separately from the package upgrade.
- For values saved as integers by 1.0.0, use the original
  `group.parameter.copyWith(clearL: true)` if the old length was local to
  generation. Construct `DhPrivateKey` and `DhPublicKey` with those parameters,
  then verify the pair as above.
- For custom groups, restore the trusted subgroup order independently and
  check the [parameter requirements](#parameters-and-key-agreement).
  Incorrect pairs, unsafe parameters and peers outside the subgroup are
  rejected. See the [breaking changes](https://pub.dev/packages/diffie_hellman/changelog)
  for other code changes.

## New sessions

Authenticate the peer's public key in your protocol, for example with a
verified signature or certificate. The engine checks its mathematical
validity. For new applications, use `deriveKey()` to derive symmetric key
bytes. Agree on a session salt and bind the context and both parties' roles
in your protocol. Both `salt` and `info` must contain bytes in the range
0–255. For text, use an agreed encoding such as UTF-8. The following example
uses illustrative inputs.

```dart
import 'dart:convert';

import 'package:diffie_hellman/diffie_hellman.dart';

void main() {
  final alice = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072)..generateKeyPair();
  final bob = DhPkcs3Engine.fromGroup(DhGroup.ffdhe3072)..generateKeyPair();

  final salt = utf8.encode('example-session-salt');
  final aliceKey = alice.deriveKey(
    bob.publicKey!,
    salt: salt,
    info: utf8.encode('example context'),
  );
  final bobKey = bob.deriveKey(
    alice.publicKey!,
    salt: salt,
    info: utf8.encode('example context'),
  );

  print(base64Encode(aliceKey) == base64Encode(bobKey));
}
```

## Named groups

Prefer `DhGroup.ffdhe3072` or stronger for new protocols where practical.
Groups 1, 2, 5 and 22 are deprecated. Groups 23 and 24 remain available for
compatibility and are discouraged for new use.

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

RFC 7919 groups correspond to TLS identifiers 256–260 in table order and use
that specification's strength estimates. Other rows show approximate strength
classes for finite fields. The private length alone does not determine strength.

## Parameters and key agreement

For new sessions, choose a named group such as `DhGroup.ffdhe3072`. The engine
recognizes the modulus `p` and generator `g` by value, recovers the named
subgroup order `q` when omitted, and checks every peer's membership. A peer can
omit or use a different private generation length `l`.

For custom domains, provision `p`, `g` and `q` from a trusted source.
`DhParameter.validated()` and the engine check the generator, divisibility and
primality. Each custom prime gets 64 Miller–Rabin rounds with independent,
securely sampled bases. The package accepts custom moduli of 2048–8192 bits and
subgroup orders of at least 224 bits. Validate once and reuse the instance.
An explicit private length must meet the named group's generation minimum
(or the 224-bit custom minimum) and leave enough distinct values below `q`.
RFC 5114 groups use the full interval from 2 through `q − 1` by default.

`fromKeyPair()` checks the private range, any declared exact length, and the
public value derived from that private key. It is ready to use immediately.
Only the deprecated `computeSecretKey()` stores the raw integer. Each new
agreement, derivation or key generation clears that stored reference. Pure Dart
offers no guarantee of constant-time private arithmetic or erasure of secrets
from memory.

## Key formats

- `toPem()` writes standard public or private keys using PKCS#3 parameters by
  default. PKCS#3 carries `p`, `g` and optional `l`. Headers and Base64 use
  the PEM text format. The enclosed binary key value is a positive DER integer.
- Use `toPem(encoding: DhKeyEncoding.x942)` for a custom subgroup order. X9.42
  carries `p`, `g` and `q`. That format has no `l` field. Standalone
  `DH PARAMETERS` uses PKCS#3. Export that would lose a custom order throws.
- Readers accept up to 16 KiB of PEM text and 8192-bit DH integers. They accept
  PKCS#8 version 0 private-key attributes and X9.42 validation fields. These
  annotations are consumed as metadata and omitted when writing a key.

## References

- [PKCS #3](https://www.teletrust.de/fileadmin/files/oid/oid_pkcs-3v1-4.pdf) and
  [Diffie-Hellman agreement and public key validation](https://www.rfc-editor.org/rfc/rfc2631.html#section-2.1)
- Named groups in [RFC 2409](https://www.rfc-editor.org/rfc/rfc2409),
  [RFC 3526](https://www.rfc-editor.org/rfc/rfc3526),
  [RFC 5114](https://www.rfc-editor.org/rfc/rfc5114) and
  [RFC 7919](https://www.rfc-editor.org/rfc/rfc7919)
- NIST guidance on [key establishment](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-56Ar3.pdf)
  and [key management](https://nvlpubs.nist.gov/nistpubs/SpecialPublications/NIST.SP.800-57pt1r5.pdf)

## Issues and feedback

Report bugs and feature requests in the [issue tracker](https://github.com/Xeertz-Org/diffie_hellman/issues).
