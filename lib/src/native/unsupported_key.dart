import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_encrypted_private_key.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';

/// No private key can be constructed on a target without dart:ffi.
abstract final class OpenSslKey {
  static bool supports(EcdhCurve curve) => false;

  static Never _unsupported(EcdhCurve curve) => throw UnsupportedError(
    '${curve.algorithm} is unavailable on this platform.',
  );

  factory OpenSslKey.generate(EcdhCurve curve) => _unsupported(curve);

  factory OpenSslKey.fromBytes(EcdhCurve curve, List<int> bytes) =>
      _unsupported(curve);

  factory OpenSslKey.fromEncryptedPrivateKey(
    EcdhEncryptedPrivateKey backup,
    Uint8List password,
    EcdhPublicKey expectedPublicKey,
  ) => _unsupported(expectedPublicKey.curve);

  EcdhPublicKey get publicKey;
  bool get isDisposed;
  EcdhEncryptedPrivateKey exportEncryptedPrivateKey(Uint8List password);
  void dispose();

  ({Uint8List first, Uint8List? second}) derive(
    EcdhPublicKey peer, {
    required Uint8List salt,
    required Uint8List info,
    Uint8List? secondInfo,
    required int length,
  });
}
