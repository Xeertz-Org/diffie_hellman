import 'dart:typed_data';

import 'package:diffie_hellman/src/keys/dh_key.dart';
import 'package:diffie_hellman/src/keys/dh_private_key.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:meta/meta.dart';

abstract class DhEngine {
  DhPublicKey? get publicKey;

  DhPrivateKey? get privateKey;

  DhKeyPair? get keyPair;

  @Deprecated(
    'Raw Diffie-Hellman output is not suitable as key material. '
    'Use computeSharedSecretBytes() for protocol KDF input or deriveKey() '
    'for derived key material instead.',
  )
  BigInt? get secretKey;

  DhKeyPair generateKeyPair();

  @Deprecated(
    'Raw Diffie-Hellman output is not suitable as key material. '
    'Use computeSharedSecretBytes() for protocol KDF input or deriveKey() '
    'for derived key material instead.',
  )
  BigInt computeSecretKey(BigInt otherPublicValue);

  Uint8List computeSharedSecretBytes(DhPublicKey otherPublicKey);

  Uint8List deriveKey(
    DhPublicKey otherPublicKey, {
    required List<int> salt,
    List<int> info = const [],
    int length = 32,
  });

  @protected
  DhPrivateKey generatePrivateKey();

  @protected
  DhPublicKey generatePublicKey(BigInt privateValue);
}
