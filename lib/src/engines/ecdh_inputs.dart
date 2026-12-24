import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';

/// Validate before allocating or sending anything to a worker.
void checkAgreement(
  EcdhCurve curve,
  EcdhPublicKey peer,
  int length, {
  required bool disposed,
}) {
  if (disposed) throw StateError('The private key has been disposed');
  checkPeerCurve(curve, peer);
  checkDerivedLength(length);
}

void checkPeerCurve(EcdhCurve curve, EcdhPublicKey peer) {
  if (peer.curve != curve) {
    throw ArgumentError('Expected a key on the same curve', 'otherPublicKey');
  }
}

Uint8List checkedInfo(EcdhCurve curve, List<int> info) =>
    checkedBytes(info, 'info', maxLength: curve.maxInfoLength);
