import 'package:diffie_hellman/src/keys/codec/dh_private_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';

/// A secret Diffie-Hellman exponent and its group parameters.
///
/// Keep [value] and the unencrypted output of [toPem] out of logs and
/// protect them in storage.
class DhPrivateKey extends DhKey {
  /// Wraps an existing exponent without checking its range or bit length.
  ///
  /// Verify the matching public key and exponent with
  /// `DhPkcs3Engine.fromKeyPair` before using an imported pair.
  DhPrivateKey(super.value, {required super.parameter})
    : super(codec: DhPrivateKeyCodec());

  /// Reads an unencrypted PKCS#8 version 0 `PRIVATE KEY` PEM block.
  ///
  /// Accepts PKCS#3 and X9.42 parameters. Throws [FormatException] for
  /// malformed or unsupported input. Choose [DhPrivateKey.fromLegacyPem]
  /// for keys written by the package's 1.x exporter.
  factory DhPrivateKey.fromPem(String pem) =>
      DhKey.fromPem(pem, codec: DhPrivateKeyCodec()) as DhPrivateKey;

  /// Reads a private key written by the 1.x exporter.
  ///
  /// For the historical defaults on groups 1, 2, 5, 14 and 22–24, an
  /// exponent at or above the subgroup order is reduced modulo that order.
  /// This preserves the public value and the secret with a valid peer in
  /// the same subgroup. A result of zero or one throws [FormatException].
  ///
  /// Select this reader by the stored format. The same bytes can produce a
  /// different value with [DhPrivateKey.fromPem]. Verify the pair with
  /// `DhPkcs3Engine.fromKeyPair` before replacing stored keys.
  factory DhPrivateKey.fromLegacyPem(String pem) =>
      DhPrivateKeyCodec(legacy: true).decode(pem);

  @override
  String toString() => 'DhPrivateKey';
}
