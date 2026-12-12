import 'package:diffie_hellman/src/keys/codec/dh_public_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';

/// A Diffie-Hellman public value and its group parameters.
///
/// The engine checks the peer's group and public value during key agreement.
/// Your protocol must also authenticate the peer's identity.
class DhPublicKey extends DhKey {
  /// Wraps a public value without checking its range or subgroup membership.
  DhPublicKey(super.value, {required super.parameter})
    : super(codec: DhPublicKeyCodec());

  /// Reads a standard `PUBLIC KEY` PEM block with PKCS#3 or X9.42 parameters.
  ///
  /// Throws [FormatException] for malformed or unsupported input. Choose
  /// [DhPublicKey.fromLegacyPem] for keys written by the 1.x exporter.
  factory DhPublicKey.fromPem(String pem) =>
      DhKey.fromPem(pem, codec: DhPublicKeyCodec()) as DhPublicKey;

  /// Reads the raw unsigned public value written by the 1.x exporter.
  ///
  /// Select this reader by the stored format or authenticated protocol
  /// version. The same bytes can produce a different value with
  /// [DhPublicKey.fromPem], even when both readers succeed.
  factory DhPublicKey.fromLegacyPem(String pem) =>
      DhPublicKeyCodec(legacy: true).decode(pem);

  /// Writes the unsigned public key format for a peer using the 1.x reader.
  ///
  /// Use [toPem] once both peers support standard keys. Throws
  /// [UnsupportedError] if PKCS#3 would discard a custom subgroup order.
  String toLegacyPem() =>
      DhPublicKeyCodec(legacy: true).encode(this).replaceAll('\n', '');
}
