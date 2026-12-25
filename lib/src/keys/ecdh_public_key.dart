import 'dart:typed_data';

import 'package:diffie_hellman/src/base/pem_block.dart';
import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/codec/ecdh_public_key_codec.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';

/// An immutable RFC 7748 public key.
///
/// The engine checks whether the key gives a valid shared secret during
/// agreement. Authenticate the key separately in your protocol.
final class EcdhPublicKey {
  static const _pem = PemBlock('PUBLIC KEY');

  /// The curve used by this key.
  final EcdhCurve curve;

  /// The exact wire representation, as a read-only list of bytes.
  final Uint8List bytes;

  /// Copies [bytes] in RFC 7748 format, without reversing their order.
  ///
  /// Throws [ArgumentError] for an incorrect length or an out-of-range byte.
  EcdhPublicKey.fromBytes(List<int> bytes, {required this.curve})
    : bytes = checkedBytes(
        bytes,
        'bytes',
        length: curve.keyLength,
      ).asUnmodifiableView();

  /// Reads RFC 8410 SubjectPublicKeyInfo and rejects other key formats with
  /// a [FormatException].
  factory EcdhPublicKey.fromDer(Uint8List der) {
    final (curve, bytes) = EcdhPublicKeyCodec.decodeDer(der);
    return EcdhPublicKey.fromBytes(bytes, curve: curve);
  }

  /// Reads a single RFC 8410 `PUBLIC KEY` block.
  ///
  /// Throws [FormatException] for malformed or unsupported input.
  factory EcdhPublicKey.fromPem(String pem) =>
      EcdhPublicKey.fromDer(_pem.decode(pem));

  /// Writes the RFC 8410 SubjectPublicKeyInfo as DER bytes.
  Uint8List toDer() => EcdhPublicKeyCodec.encodeDer(curve, bytes);

  /// Writes an RFC 8410 `PUBLIC KEY` block.
  String toPem() => _pem.encode(toDer());

  @override
  bool operator ==(Object other) =>
      other is EcdhPublicKey &&
      other.curve == curve &&
      compareBytes(bytes, other.bytes) == 0;

  @override
  int get hashCode => Object.hash(curve, Object.hashAll(bytes));

  @override
  String toString() => 'EcdhPublicKey(${curve.algorithm})';
}
