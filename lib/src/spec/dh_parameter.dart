import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/spec/codec/dh_parameter_codec.dart';
import 'package:diffie_hellman/src/utils/dh_random_generator.dart';
import 'package:equatable/equatable.dart';
import 'package:meta/meta.dart';

/// The mathematical group for key agreement and an optional private length.
///
/// The engine recognizes named groups by [p] and [g]. For custom groups,
/// obtain [p], [g] and [q] from a trusted source and use [DhParameter.validated].
final class DhParameter extends Equatable {
  /// Largest supported modulus size in bits.
  static const int maxModulusBits = 8192;
  static const int _minCustomModulusBits = 2048;
  static const int _minCustomSubgroupBits = 224;
  static const int _primalityRounds = 64;

  /// Prime modulus of the multiplicative group.
  final BigInt p;

  /// Generator of the subgroup used for agreement.
  final BigInt g;

  /// Exact private exponent length in bits, when specified.
  ///
  /// This is a local generation setting. Peers may use different lengths.
  final int? l;

  /// Prime order of the subgroup, when supplied or recognized.
  final BigInt? q;

  late final bool _generatorInSubgroup =
      q != null && g.modPow(q!, p) == BigInt.one;

  /// Checks parameter bounds and the generator when [q] is supplied.
  ///
  /// Throws [ArgumentError] for an invalid range, a conflicting named order
  /// or a generator outside the supplied subgroup. Primality and generation
  /// policy checks for custom groups take place at engine construction.
  DhParameter({required this.p, required this.g, this.l, this.q}) {
    _checkBounds();
    final known = _checkKnownOrder();
    if (known == null && q != null && !_generatorInSubgroup) {
      throw ArgumentError('Generator must belong to the supplied subgroup');
    }
  }

  /// Builds a bounded representation. Trust is established by value at use.
  @internal
  DhParameter.predefined({required this.p, required this.g, this.l, this.q}) {
    _checkBounds();
  }

  /// Parses the domain without running an expensive public-key operation.
  @internal
  factory DhParameter.fromFields({
    required BigInt p,
    required BigInt g,
    int? l,
    BigInt? q,
  }) {
    final known = findKnownParameters(p, g);
    if (q != null && known != null && q != known.q) {
      throw const FormatException('Unexpected subgroup order');
    }
    if (known != null && l == known.l) return known;
    return DhParameter.predefined(p: p, g: g, l: l, q: q ?? known?.q);
  }

  /// Resolves named groups or validates a custom subgroup for key agreement.
  ///
  /// Named groups supply their own order and default private length.
  /// Custom groups require a 2048–8192 bit [p] and a [q] of at least 224
  /// bits. Both must pass probable-prime checks, [q] must divide `p - 1`
  /// and [g] must belong to the subgroup. Reuse the validated instance to
  /// avoid repeating these checks.
  ///
  /// Throws [ArgumentError] if a check fails or [l] leaves too few possible
  /// private exponents below the subgroup order.
  factory DhParameter.validated({
    required BigInt p,
    required BigInt g,
    int? l,
    BigInt? q,
  }) => DhParameter.predefined(p: p, g: g, l: l, q: q).forKeyAgreement;

  /// Reads a PKCS#3 `DH PARAMETERS` PEM block.
  ///
  /// Recovers [q] for named groups. For custom groups, supply a trusted
  /// order before key agreement. Throws [FormatException] for malformed
  /// or unsupported input.
  factory DhParameter.fromPem(String pem) => DhParameterCodec().decode(pem);

  /// Writes [p], [g] and optional [l] as a PKCS#3 `DH PARAMETERS` PEM block.
  ///
  /// Throws [UnsupportedError] if this would discard a custom [q]. Use
  /// X9.42 when exporting a key with such an order.
  String toPem() => DhParameterCodec().encode(this);

  @internal
  late final DhParameter forKeyAgreement = _validateForAgreement();

  /// Resolves an imported pair's domain without running primality checks.
  /// The engine must still validate the domain and the declared length of x.
  @internal
  DhParameter forKeyPair(DhParameter public) {
    if (!isCompatibleWith(public)) {
      throw ArgumentError('The keys must use the same domain');
    }
    final order = q ?? public.q;
    final known = findKnownParameters(p, g);
    // 1.x recorded q.bitLength for RFC 5114 keys. Keep the original length
    // for checking x, then use the full subgroup interval for future keys.
    if (known != null &&
        known.l == null &&
        l == known.q!.bitLength &&
        (order == null || order == known.q)) {
      return known;
    }
    if (q == null && order != null) {
      return DhParameter.predefined(p: p, g: g, l: l, q: order);
    }
    return this;
  }

  /// Compares the mathematical domain. An omitted order uses the local domain.
  @internal
  bool isCompatibleWith(DhParameter peer) =>
      p == peer.p &&
      g == peer.g &&
      (q == null || peer.q == null || peer.q == q);

  @internal
  bool get supportsPkcs3 => q == null || findKnownParameters(p, g)?.q == q;

  /// Copies these parameters, retaining any fields omitted or set to null.
  ///
  /// Use [clearL] or [clearQ] to remove the private length or subgroup order.
  /// Throws [ArgumentError] if a field is both set and cleared or if the
  /// resulting values fail the checks in [DhParameter.new].
  DhParameter copyWith({
    BigInt? p,
    BigInt? g,
    int? l,
    BigInt? q,
    bool clearL = false,
    bool clearQ = false,
  }) {
    if (clearL && l != null) throw ArgumentError('Cannot both set and clear l');
    if (clearQ && q != null) throw ArgumentError('Cannot both set and clear q');
    return DhParameter(
      p: p ?? this.p,
      g: g ?? this.g,
      l: clearL ? null : l ?? this.l,
      q: clearQ ? null : q ?? this.q,
    );
  }

  void _checkBounds() {
    if (p.bitLength > maxModulusBits || p <= BigInt.from(3) || p.isEven) {
      throw ArgumentError(
        'p must be odd, greater than 3 and at most $maxModulusBits bits',
      );
    }
    if (g < BigInt.two || g > p - BigInt.two) {
      throw ArgumentError('g must satisfy 2 <= g <= p - 2');
    }
    if (l != null && (l! < 2 || l! > (q ?? p).bitLength)) {
      throw ArgumentError('Private length is out of range');
    }
    if (q != null &&
        (q! <= BigInt.two ||
            q! >= p ||
            q!.isEven ||
            (p - BigInt.one) % q! != BigInt.zero)) {
      throw ArgumentError('q must be an odd divisor of p - 1 greater than 2');
    }
  }

  DhParameter? _checkKnownOrder() {
    final known = findKnownParameters(p, g);
    if (known != null && q != null && q != known.q) {
      throw ArgumentError('Unexpected subgroup order for this named group');
    }
    return known;
  }

  DhParameter _validateForAgreement() {
    final known = _checkKnownOrder();
    final order = known?.q ?? q;
    if (order == null ||
        (known == null &&
            (p.bitLength < _minCustomModulusBits ||
                order.bitLength < _minCustomSubgroupBits))) {
      throw ArgumentError(
        'Custom groups require p of at least $_minCustomModulusBits bits and q of at least $_minCustomSubgroupBits bits',
      );
    }
    final length = l ?? known?.l;
    if (length != null) {
      final minimum =
          known?.l ??
          (order.bitLength < _minCustomSubgroupBits
              ? order.bitLength
              : _minCustomSubgroupBits);
      final lower = BigInt.one << (length - 1);
      final upper = privateUpperBound(order, length);
      if (length < minimum || upper - lower < (BigInt.one << (minimum - 1))) {
        throw ArgumentError(
          'Private length leaves too few possible exponents for this group',
        );
      }
    }
    if (known != null) {
      if (length == known.l) return known;
      if (q == null) {
        return DhParameter.predefined(p: p, g: g, l: length, q: order);
      }
    } else if (!_isProbablePrime(order) ||
        !_isProbablePrime(p) ||
        !_generatorInSubgroup) {
      throw ArgumentError('Invalid custom prime-order subgroup');
    }
    return this;
  }

  @internal
  static BigInt privateUpperBound(BigInt order, int length) {
    final limit = BigInt.one << length;
    return order < limit ? order : limit;
  }

  static bool _isProbablePrime(BigInt n) {
    final minusOne = n - BigInt.one;
    BigInt d = minusOne;
    int shifts = 0;
    while (d.isEven) {
      d >>= 1;
      shifts++;
    }
    for (int i = 0; i < _primalityRounds; i++) {
      final base = DhRandomGenerator.inRange(BigInt.two, minusOne);
      BigInt x = base.modPow(d, n);
      if (x == BigInt.one || x == minusOne) continue;
      for (int j = 1; j < shifts && x != minusOne; j++) {
        x = x * x % n;
      }
      if (x != minusOne) return false;
    }
    return true;
  }

  @override
  List<Object?> get props => [p, g, l, q];
}
