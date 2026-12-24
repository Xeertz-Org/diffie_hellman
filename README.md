# Diffie-Hellman for Dart

Pure Dart implementation of classical finite-field Diffie-Hellman with
[16 named groups](#named-groups), PEM import and export, and HKDF-SHA256
key derivation. It doesn't provide post-quantum protection.

> **Upgrading from 1.x?** The PEM format changed in 2.0.0. You can
> [keep your key pair](#upgrading-from-1x) and
> [work with 1.x clients](#running-1x-and-200-together).

## Installation

Requires Dart `>=3.9.0 <4.0.0`. Update `pubspec.yaml`, then run `dart pub get`.

```yaml
dependencies:
  diffie_hellman: ^2.1.0
```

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

- `deriveKey()` derives a symmetric key with HKDF-SHA256.
- [`deriveDirectionalKeys()`](#separate-keys-for-sending-and-receiving) derives
  a sending key and a receiving key from the same shared secret.
- `computeSharedSecretBytes()` returns the raw secret padded to the modulus width.
- `computeSecretKey()` (deprecated) returns the raw integer. It's the only
  method that stores it in `secretKey`. The next agreement, derivation or
  key generation clears that reference.

Dart doesn't guarantee constant-time arithmetic or secure erasure from memory.

## Key formats

Standard PEM wraps Base64 data in headers. Both public and private key
values are encoded as positive DER integers.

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

[API documentation](https://pub.dev/documentation/diffie_hellman/latest/) ·
[Changelog and breaking changes](https://pub.dev/packages/diffie_hellman/changelog) ·
[Bugs and feature requests](https://github.com/Xeertz-Org/diffie_hellman/issues)
