/// Finite-field and elliptic-curve Diffie-Hellman key agreement.
///
/// Choose a group agreed by both parties, such as [DhGroup.ffdhe3072].
/// Create a [DhPkcs3Engine] and call [DhPkcs3Engine.generateKeyPair].
/// Authenticate the peer's public key before deriving application keys.
/// Use [DhPkcs3Engine.deriveKey] for one key or
/// [DhDirectionalKeyDerivation.deriveDirectionalKeys] for separate sending
/// and receiving keys.
///
/// On every platform, [DhPkcs3Engine] runs on the caller and [DhSession]
/// runs in the background. In browsers only the session needs [DhWebAssets].
///
/// For X25519, X448 or P-256, add `diffie_hellman_native` to the application.
/// Use [EcdhEngine.generate] for synchronous native calls or [EcdhSession]
/// for background work. In browsers, elliptic-curve agreement requires
/// [EcdhSession] with [EcdhWebAssets]. Use [DhSession.supports] or
/// [EcdhSession.supports] to check an optional choice before opening.
/// Dispose of each session or elliptic engine in a `finally` block.
/// Public key formats work on all platforms without the native library.
///
/// Sessions never export private keys. For a long-lived identity, create and
/// save the pair first with [DhPkcs3Engine.generateKeyPair] or
/// [EcdhCurve.generatePrivateKeyBytes]. Reopen it with [DhSession.fromKeyPair]
/// or [EcdhSession.fromPrivateKeyBytes]. Your app must protect the saved keys.
///
/// To migrate keys exported by this package's 1.x releases, use
/// [DhPublicKey.fromLegacyPem] and [DhPrivateKey.fromLegacyPem]. Verify
/// the pair with [DhPkcs3Engine.fromKeyPair] before updating storage.
library;

export 'src/engines/dh_pkcs3_engine.dart' hide dhDirectionalKeys;
export 'src/engines/ecdh_engine.dart'
    show EcdhEngine, X25519Engine, X448Engine, P256Engine, EcdhDirectionalKeys;
export 'src/groups/dh_group.dart';
export 'src/groups/ecdh_curve.dart' show EcdhCurve;
export 'src/keys/dh_key.dart' show DhKeyPair;
export 'src/keys/dh_key_encoding.dart';
export 'src/keys/dh_private_key.dart';
export 'src/keys/dh_public_key.dart';
export 'src/keys/directional_keys.dart';
export 'src/keys/ecdh_public_key.dart';
export 'src/session/key_agreement_session.dart';
export 'src/session/web_assets.dart' show DhWebAssets, EcdhWebAssets;
export 'src/spec/dh_parameter.dart';
