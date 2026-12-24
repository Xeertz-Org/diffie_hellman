/// Finite-field and elliptic-curve Diffie-Hellman key agreement.
///
/// Choose a group agreed by both parties, such as [DhGroup.ffdhe3072].
/// Create a [DhPkcs3Engine] and call [DhPkcs3Engine.generateKeyPair].
/// Authenticate the peer's public key before deriving application keys.
/// Use [DhPkcs3Engine.deriveKey] for one key or
/// [DhDirectionalKeyDerivation.deriveDirectionalKeys] for separate sending
/// and receiving keys.
///
/// For X25519 or X448, add `diffie_hellman_native` to the application.
/// Check [EcdhEngine.supports] before calling [EcdhEngine.generate].
/// Release the private key with [EcdhEngine.dispose] in a `finally` block.
/// Public key formats work on all platforms without the native library.
///
/// To migrate keys exported by this package's 1.x releases, use
/// [DhPublicKey.fromLegacyPem] and [DhPrivateKey.fromLegacyPem]. Verify
/// the pair with [DhPkcs3Engine.fromKeyPair] before updating storage.
library;

export 'src/engines/dh_pkcs3_engine.dart';
export 'src/engines/ecdh_engine.dart';
export 'src/groups/dh_group.dart';
export 'src/groups/ecdh_curve.dart';
export 'src/keys/dh_key.dart' show DhKeyPair;
export 'src/keys/dh_key_encoding.dart';
export 'src/keys/dh_private_key.dart';
export 'src/keys/dh_public_key.dart';
export 'src/keys/ecdh_encrypted_private_key.dart';
export 'src/keys/ecdh_public_key.dart';
export 'src/spec/dh_parameter.dart';
