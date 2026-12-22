import 'dart:math' show min;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman/src/engines/dh_engine.dart';
import 'package:diffie_hellman/src/groups/dh_group.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/keys/dh_key.dart';
import 'package:diffie_hellman/src/keys/dh_private_key.dart';
import 'package:diffie_hellman/src/keys/dh_public_key.dart';
import 'package:diffie_hellman/src/spec/dh_parameter.dart';
import 'package:diffie_hellman/src/utils/dh_random_generator.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';
import 'package:meta/meta.dart';

/// Finite-field Diffie-Hellman agreement with a named or validated custom group.
///
/// Generate a local pair with [generateKeyPair] or import one with
/// [DhPkcs3Engine.fromKeyPair]. Authenticate the peer's public key in your
/// protocol. This engine checks group membership but cannot verify identity.
///
/// Use [deriveKey] for one application key or
/// [DhDirectionalKeyDerivation.deriveDirectionalKeys] for a key per direction.
/// Dart's integer arithmetic provides no guarantee of constant-time execution
/// or secure memory erasure.
class DhPkcs3Engine implements DhEngine {
  /// Validated group parameters and the local policy for generating keys.
  final DhParameter parameter;

  DhKeyPair? _keyPair;
  BigInt? _secretKey;

  /// The local public key to share with the peer, or null without a [keyPair].
  @override
  DhPublicKey? get publicKey => _keyPair?.publicKey;

  /// The local private key, or null without a [keyPair]. Keep it secret.
  @override
  DhPrivateKey? get privateKey => _keyPair?.privateKey;

  /// The current local pair, or null until one is imported or generated.
  @override
  DhKeyPair? get keyPair => _keyPair;

  /// The last result of [computeSecretKey], or null if no result is retained.
  ///
  /// Starting another agreement, derivation or generation clears this
  /// reference even if that operation fails.
  @Deprecated(
    'Raw Diffie-Hellman output is not suitable as key material. '
    'Use computeSharedSecretBytes() for protocol KDF input or deriveKey() '
    'for derived key material instead.',
  )
  @override
  BigInt? get secretKey => _secretKey;

  DhPkcs3Engine._({required this.parameter, DhKeyPair? keyPair})
    : _keyPair = keyPair;

  /// Creates an engine for [group] with no local keys.
  factory DhPkcs3Engine.fromGroup(DhGroup group) =>
      DhPkcs3Engine.fromParameter(group.parameter);

  /// Creates an engine with no local keys after validating [parameter].
  ///
  /// Recognizes named groups by modulus and generator. For a custom group,
  /// supply a trusted subgroup order. Throws [ArgumentError] if the domain
  /// or private length fails the checks described by [DhParameter.validated].
  factory DhPkcs3Engine.fromParameter(DhParameter parameter) =>
      DhPkcs3Engine._(parameter: parameter.forKeyAgreement);

  /// Verifies [keyPair] and returns an engine ready for agreement.
  ///
  /// Throws [ArgumentError] for an invalid domain, a private exponent outside
  /// the subgroup range or of the wrong declared length, or a public key
  /// that does not match the private key. Calling [generateKeyPair] replaces
  /// the imported pair.
  factory DhPkcs3Engine.fromKeyPair(DhKeyPair keyPair) {
    final local = keyPair.privateKey.parameter;
    final known = findKnownParameters(local.p, local.g);
    final suppliedOrder = local.q ?? keyPair.publicKey.parameter.q;
    // 1.x recorded q.bitLength for RFC 5114 keys. Check that length against
    // the imported x, then use the full subgroup interval for future keys.
    final legacyLength =
        known != null &&
        known.l == null &&
        local.l == known.q!.bitLength &&
        (suppliedOrder == null || suppliedOrder == known.q);
    final DhParameter domain;
    if (legacyLength) {
      domain = known;
    } else if (local.q == null && suppliedOrder != null) {
      domain = DhParameter.validated(
        p: local.p,
        g: local.g,
        l: local.l,
        q: suppliedOrder,
      );
    } else {
      domain = local.forKeyAgreement;
    }
    final x = keyPair.privateKey.value;
    final declaredLength = keyPair.privateKey.parameter.l;
    if (!domain.isCompatibleWith(keyPair.publicKey.parameter) ||
        x < BigInt.two ||
        x >= domain.q! ||
        (declaredLength != null && x.bitLength != declaredLength) ||
        keyPair.publicKey.value != domain.g.modPow(x, domain.p)) {
      throw ArgumentError('Invalid Diffie-Hellman key pair');
    }
    return DhPkcs3Engine._(parameter: domain, keyPair: keyPair);
  }

  /// Returns the raw shared integer and stores it in [secretKey].
  ///
  /// Assumes [otherPublicValue] uses the local group. Throws [StateError]
  /// without a local pair and [ArgumentError] for a value outside the valid
  /// range or subgroup. Use [deriveKey] for symmetric key material.
  @Deprecated(
    'Raw Diffie-Hellman output is not suitable as key material. '
    'Use computeSharedSecretBytes() for protocol KDF input or deriveKey() '
    'for derived key material instead.',
  )
  @override
  BigInt computeSecretKey(BigInt otherPublicValue) {
    _secretKey = null;
    _validateReady();
    _validatePublicValue(otherPublicValue);
    return _secretKey = otherPublicValue.modPow(privateKey!.value, parameter.p);
  }

  BigInt _computeSharedSecret(DhPublicKey otherPublicKey) {
    _secretKey = null;
    _validateReady();
    if (!parameter.isCompatibleWith(otherPublicKey.parameter)) {
      throw ArgumentError('Public key parameters must match this engine');
    }
    _validatePublicValue(otherPublicKey.value);
    return otherPublicKey.value.modPow(privateKey!.value, parameter.p);
  }

  /// Computes the raw shared secret for a protocol's key derivation function.
  ///
  /// The result is big-endian and left-padded with zeros to the modulus
  /// width in bytes. Use [deriveKey] for application key bytes.
  ///
  /// Throws [StateError] without a local pair and [ArgumentError] if
  /// [otherPublicKey] has incompatible parameters or an invalid public value.
  @override
  Uint8List computeSharedSecretBytes(DhPublicKey otherPublicKey) {
    BigInt secret = _computeSharedSecret(otherPublicKey);
    int length = (parameter.p.bitLength + 7) >> 3;
    return secret.toBigEndianBytes(length: length);
  }

  /// Derives [length] bytes with HKDF-SHA256 after validating [otherPublicKey].
  ///
  /// Both peers must agree on the session [salt] and context [info].
  /// Use distinct contexts for different key purposes. Each element must
  /// be a byte in 0..255. The default [length] is 32 bytes.
  /// For separate sending and receiving keys, use
  /// [DhDirectionalKeyDerivation.deriveDirectionalKeys] to compute the shared
  /// secret only once.
  ///
  /// Throws [ArgumentError] for invalid bytes, a [length] outside 1..8160
  /// or an incompatible or invalid peer key. Throws [StateError] without
  /// a local pair. See [RFC 5869](https://www.rfc-editor.org/rfc/rfc5869).
  @override
  Uint8List deriveKey(
    DhPublicKey otherPublicKey, {
    required List<int> salt,
    List<int> info = const [],
    int length = 32,
  }) {
    _secretKey = null;
    _checkLength(length);
    _checkBytes(salt, 'salt');
    _checkBytes(info, 'info');
    final sharedSecret = computeSharedSecretBytes(otherPublicKey);
    return _expand(_extract(sharedSecret, salt), info, length);
  }

  static void _checkLength(int length) {
    if (length <= 0) {
      throw ArgumentError.value(length, 'length', 'Must be positive');
    }
    if (length > 255 * 32) {
      throw ArgumentError.value(
        length,
        'length',
        'Must be no greater than 8160 bytes for HKDF-SHA256',
      );
    }
  }

  static Hmac _extract(Uint8List sharedSecret, List<int> salt) {
    final pseudoRandomKey = Hmac(sha256, salt).convert(sharedSecret).bytes;
    return Hmac(sha256, pseudoRandomKey);
  }

  static Uint8List _expand(Hmac expand, List<int> info, int length) {
    final output = Uint8List(length);
    List<int> previousBlock = const [];
    int blockIndex = 1;

    int offset = 0;
    while (offset < length) {
      final input = BytesBuilder(copy: false)
        ..add(previousBlock)
        ..add(info)
        ..addByte(blockIndex);
      previousBlock = expand.convert(input.toBytes()).bytes;
      final end = min(offset + previousBlock.length, length);
      output.setRange(offset, end, previousBlock);
      offset = end;
      blockIndex++;
    }

    return output;
  }

  static void _checkBytes(List<int> values, String name) {
    if (values is! Uint8List && values.any((n) => n < 0 || n > 255)) {
      throw ArgumentError('Expected only bytes in 0..255', name);
    }
  }

  void _validateReady() {
    if (_keyPair == null) {
      throw StateError(
        'Key pair not generated. Call generateKeyPair() method first',
      );
    }
  }

  void _validatePublicValue(BigInt value) {
    if (value <= BigInt.one || value >= parameter.p - BigInt.one) {
      throw ArgumentError('Public value must satisfy 2 <= y <= p - 2');
    }
    final valid = _namedSafePrime
        ? _isQuadraticResidue(value, parameter.p)
        : value.modPow(parameter.q!, parameter.p) == BigInt.one;
    if (!valid) {
      throw ArgumentError('Public value is outside the expected subgroup');
    }
  }

  late final bool _namedSafePrime =
      findKnownParameters(parameter.p, parameter.g) != null &&
      parameter.q == (parameter.p - BigInt.one) >> 1;

  // For a known safe prime, the subgroup is exactly the quadratic residues.
  // Compute the Jacobi symbol using quadratic reciprocity (HAC 2.149).
  static bool _isQuadraticResidue(BigInt a, BigInt n) {
    bool positive = true;
    while (a != BigInt.zero) {
      final twos = (a & -a).bitLength - 1;
      a >>= twos;
      final nMod8 = n.toUnsigned(3).toInt();
      if (twos.isOdd && (nMod8 == 3 || nMod8 == 5)) positive = !positive;
      if (a.toUnsigned(2).toInt() == 3 && nMod8 % 4 == 3) positive = !positive;
      final remainder = n % a;
      n = a;
      a = remainder;
    }
    return n == BigInt.one && positive;
  }

  /// Generates a fresh local pair and replaces any previous [keyPair].
  ///
  /// Throws [UnsupportedError] if the platform cannot provide secure random
  /// numbers.
  @override
  DhKeyPair generateKeyPair() {
    _secretKey = null;
    DhPrivateKey privateKey = generatePrivateKey();
    return _keyPair = DhKeyPair(
      publicKey: generatePublicKey(privateKey.value),
      privateKey: privateKey,
    );
  }

  /// Samples a private exponent below the subgroup order, respecting the
  /// configured bit length when present.
  @override
  @protected
  DhPrivateKey generatePrivateKey() {
    final order = parameter.q!;
    final length = parameter.l;
    final value = length == null
        ? DhRandomGenerator.generatePrivateValueBelow(order)
        : DhRandomGenerator.inRange(
            BigInt.one << (length - 1),
            DhParameter.privateUpperBound(order, length),
          );
    return DhPrivateKey(value, parameter: parameter);
  }

  /// Computes the public key for a valid local [privateValue].
  @override
  @protected
  DhPublicKey generatePublicKey(BigInt privateValue) => DhPublicKey(
    parameter.g.modPow(privateValue, parameter.p),
    parameter: parameter,
  );
}

/// Sending and receiving keys for the local peer in one session.
///
/// Returned by [DhDirectionalKeyDerivation.deriveDirectionalKeys].
/// Keep both keys private.
final class DhDirectionalKeys {
  /// The key for outgoing messages. It matches the other peer's [receive] key.
  final Uint8List send;

  /// The key for incoming messages. It matches the other peer's [send] key.
  final Uint8List receive;

  DhDirectionalKeys._({required this.send, required this.receive});

  @override
  String toString() => 'DhDirectionalKeys';
}

/// Adds [deriveDirectionalKeys] to [DhPkcs3Engine] for two-way communication.
extension DhDirectionalKeyDerivation on DhPkcs3Engine {
  /// Derives [length] bytes per direction with HKDF-SHA256.
  ///
  /// Authenticate [otherPublicKey] before calling. The engine validates the
  /// public key and computes the shared secret once per call. It does not
  /// store the shared secret for later calls.
  ///
  /// Both peers use the same session [salt] and [length] (default 32 bytes).
  /// Choose two distinct, non-empty byte labels. Alice's [sendInfo] must
  /// match Bob's [receiveInfo], and Alice's [receiveInfo] must match Bob's
  /// [sendInfo]. Each byte in the salt and labels must be in 0..255.
  ///
  /// [DhDirectionalKeys.send] matches [DhPkcs3Engine.deriveKey] with [sendInfo]
  /// as `info`. [DhDirectionalKeys.receive] matches the same call with
  /// [receiveInfo] as `info`. Both use the supplied [salt] and [length].
  ///
  /// Throws [ArgumentError] for empty or identical labels, non-byte inputs,
  /// a [length] outside 1..8160 per key, or an invalid or incompatible peer.
  /// Throws [StateError] without a local key pair.
  DhDirectionalKeys deriveDirectionalKeys(
    DhPublicKey otherPublicKey, {
    required List<int> salt,
    required List<int> sendInfo,
    required List<int> receiveInfo,
    int length = 32,
  }) {
    final sharedSecret = computeSharedSecretBytes(otherPublicKey);
    DhPkcs3Engine._checkLength(length);
    DhPkcs3Engine._checkBytes(salt, 'salt');
    final send = _label(sendInfo, 'sendInfo');
    final receive = _label(receiveInfo, 'receiveInfo');
    if (send.length == receive.length &&
        send.indexed.every((entry) => entry.$2 == receive[entry.$1])) {
      throw ArgumentError('Direction labels must differ', 'receiveInfo');
    }

    final expand = DhPkcs3Engine._extract(sharedSecret, salt);
    return DhDirectionalKeys._(
      send: DhPkcs3Engine._expand(expand, send, length),
      receive: DhPkcs3Engine._expand(expand, receive, length),
    );
  }

  static List<int> _label(List<int> info, String name) {
    final label = List<int>.of(info, growable: false);
    if (label.isEmpty) throw ArgumentError('Expected a non-empty label', name);
    DhPkcs3Engine._checkBytes(label, name);
    return label;
  }
}
