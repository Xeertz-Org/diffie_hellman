import 'package:diffie_hellman/src/keys/codec/dh_key_codec.dart';
import 'package:diffie_hellman/src/keys/dh_key_encoding.dart';
import 'package:diffie_hellman/src/keys/dh_private_key.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:equatable/equatable.dart';

abstract class DhKey extends Equatable {
  /// The public value `y` or the secret private exponent `x` of this key.
  final BigInt value;

  /// The group parameters carried by this key.
  final DhParameter parameter;
  final DhKeyCodec _codec;

  const DhKey(this.value, {required this.parameter, required DhKeyCodec codec})
    : _codec = codec;

  factory DhKey.fromPem(String pem, {required DhKeyCodec codec}) =>
      codec.decode(pem);

  /// Writes a standard `PUBLIC KEY` or unencrypted `PRIVATE KEY` PEM block.
  ///
  /// The default [DhKeyEncoding.pkcs3] omits the subgroup order. Use
  /// [DhKeyEncoding.x942] to preserve a custom order. Protect private PEM
  /// as carefully as the private exponent itself.
  ///
  /// Throws [UnsupportedError] if the parameters cannot use [encoding], or
  /// [ArgumentError] if [value] is outside the encodable range `0 < value < p`.
  String toPem({DhKeyEncoding encoding = DhKeyEncoding.pkcs3}) =>
      _codec.encodeKey(this, encoding);

  /// Whether [encoding] supports the group parameters of this key.
  ///
  /// This check considers only the parameters. The engine validates the key
  /// value when importing a pair or computing a shared secret.
  bool supportsEncoding(DhKeyEncoding encoding) =>
      _codec.supportsKeyEncoding(this, encoding);

  @override
  List<Object> get props => [value, parameter];
}

/// A local public key and private key with compatible group parameters.
class DhKeyPair extends Equatable {
  /// The public key to share with the other party.
  final DhPublicKey publicKey;

  /// The private key to keep secret on the local device.
  final DhPrivateKey privateKey;

  /// Groups two keys after comparing their domain parameters.
  ///
  /// Throws [ArgumentError] if the moduli or generators differ, or if both
  /// keys specify different subgroup orders. The private length is local.
  /// Use `DhPkcs3Engine.fromKeyPair` to verify that the public value actually
  /// corresponds to the private exponent before using an imported pair.
  DhKeyPair({required this.publicKey, required this.privateKey}) {
    if (!privateKey.parameter.isCompatibleWith(publicKey.parameter)) {
      throw ArgumentError(
        'The public and private keys must use the same domain',
      );
    }
  }

  /// The private key parameters, including its local generation length.
  DhParameter get parameter => privateKey.parameter;

  @override
  String toString() => 'DhKeyPair';

  @override
  List<Object?> get props => [publicKey, privateKey];
}
