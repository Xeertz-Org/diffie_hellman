import 'dart:typed_data';

import 'package:diffie_hellman/src/base/pem_block.dart';
import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/codec/ecdh_public_key_codec.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';

/// An immutable elliptic-curve public key.
///
/// The engine checks whether the key gives a valid shared secret during
/// agreement. Authenticate the key separately in your protocol.
final class EcdhPublicKey {
  static const _pem = PemBlock('PUBLIC KEY');

  /// The curve used by this key.
  final EcdhCurve curve;

  /// The exact wire representation, as a read-only list of bytes.
  final Uint8List bytes;

  /// Copies raw RFC 7748 bytes or a P-256 uncompressed SEC 1 point
  /// (`04 || X || Y`, with two 32-byte big-endian coordinates).
  ///
  /// Checks the encoding, not curve membership. Throws [ArgumentError] for
  /// an incorrect length, an out-of-range byte or an invalid point prefix.
  EcdhPublicKey.fromBytes(List<int> bytes, {required this.curve})
    : bytes = checkedBytes(
        bytes,
        'bytes',
        length: curve.publicKeyLength,
      ).asUnmodifiableView() {
    if (curve == EcdhCurve.p256 && this.bytes.first != 0x04) {
      throw ArgumentError('Expected an uncompressed P-256 point', 'bytes');
    }
  }

  /// Reads SubjectPublicKeyInfo and rejects other key formats with
  /// a [FormatException].
  factory EcdhPublicKey.fromDer(Uint8List der) {
    final (curve, bytes) = EcdhPublicKeyCodec.decodeDer(der);
    try {
      return EcdhPublicKey.fromBytes(bytes, curve: curve);
    } on ArgumentError {
      throw const FormatException('Invalid public key encoding');
    }
  }

  /// Reads a single `PUBLIC KEY` block.
  ///
  /// Throws [FormatException] for malformed or unsupported input.
  factory EcdhPublicKey.fromPem(String pem) =>
      EcdhPublicKey.fromDer(_pem.decode(pem));

  /// Writes SubjectPublicKeyInfo as DER bytes.
  Uint8List toDer() => EcdhPublicKeyCodec.encodeDer(curve, bytes);

  /// Writes a `PUBLIC KEY` block.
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
