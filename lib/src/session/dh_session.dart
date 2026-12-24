part of 'key_agreement_session.dart';

/// One finite-field Diffie-Hellman key pair owned by a background worker.
///
/// Use [generate] with a named group, [fromParameter] with trusted domain
/// parameters or [fromKeyPair] with an existing pair. In browsers supply
/// [DhWebAssets] from the main package. The synchronous [DhPkcs3Engine]
/// also works in a browser and needs no worker. Neither path needs OpenSSL.
///
/// The session exposes only the public key and derived application keys.
/// Use [DhPkcs3Engine] for direct access to private key formats or raw
/// protocol inputs. Dart integers cannot be reliably erased on disposal.
final class DhSession
    extends KeyAgreementSession<DhPublicKey, DhDirectionalKeys> {
  /// The local agreement domain, including the resolved subgroup order.
  final DhParameter parameter;

  DhSession._(super.owner, super.publicKey, this.parameter) : super._();

  /// Checks whether a session is available for the named [group].
  ///
  /// Starts or reuses a worker and checks secure randomness without
  /// generating a key. All named groups share this capability. This check
  /// does not validate custom parameters or recommend a group.
  ///
  /// In a browser, supplying [webAssets] can load the worker. Returns false
  /// when the worker is unavailable or browser assets are omitted. An invalid
  /// asset URL throws [ArgumentError]. If the group is required, call
  /// [generate] directly and handle any failure there.
  static Future<bool> supports(DhGroup group, {DhWebAssets? webAssets}) =>
      KeyAgreementSession._supports(SessionFamily.dh, webAssets);

  /// Generates a new pair for [group] using the same private length policy
  /// as [DhPkcs3Engine.fromGroup]. Always await [dispose] after use.
  static Future<DhSession> generate(DhGroup group, {DhWebAssets? webAssets}) =>
      fromParameter(group.parameter, webAssets: webAssets);

  /// Validates [parameter] in the worker and generates a new pair.
  /// Supply a trusted subgroup order for custom domains. Validation follows
  /// [DhPkcs3Engine.fromParameter] and throws [ArgumentError] on failure.
  static Future<DhSession> fromParameter(
    DhParameter parameter, {
    DhWebAssets? webAssets,
  }) => _open(parameter, webAssets);

  /// Verifies and imports [keyPair] using [DhPkcs3Engine.fromKeyPair].
  /// Throws [ArgumentError] if the parameters, exponent or public value
  /// are inconsistent. The original pair remains owned by the caller.
  static Future<DhSession> fromKeyPair(
    DhKeyPair keyPair, {
    DhWebAssets? webAssets,
  }) async {
    final private = keyPair.privateKey;
    final public = keyPair.publicKey;
    final local = private.parameter;
    final peer = public.parameter;
    return _open(
      local.forKeyPair(peer),
      webAssets,
      private: private.value,
      declaredLength: local.l,
      public: DhPublicKey(public.value, parameter: peer),
    );
  }

  static Future<DhSession> _open(
    DhParameter input,
    DhWebAssets? assets, {
    BigInt? private,
    int? declaredLength,
    DhPublicKey? public,
  }) async {
    final custom = findKnownParameters(input.p, input.g) == null;
    // Custom domain validation runs only in the worker.
    final parameter = custom ? input : input.forKeyAgreement;
    final domain = (
      p: input.p.toBigEndianBytes(),
      g: input.g.toBigEndianBytes(),
      q: input.q?.toBigEndianBytes(),
      l: private == null ? input.l : declaredLength,
    );
    final request = Request(
      private == null ? Operation.generate : Operation.importKey,
      domain: domain,
      publicKey: public == null ? null : _encode(public.value, input.p),
      secret: private == null ? null : _encode(private, input.p),
    );
    return KeyAgreementSession._open(SessionFamily.dh, request, assets, (
      owner,
      bytes,
    ) {
      final value = bytes.toBigInt();
      if (value <= BigInt.one ||
          value >= input.p - BigInt.one ||
          (public != null && public.value != value)) {
        throw const FormatException('Unexpected modular public key');
      }
      return DhSession._(
        owner,
        public ?? DhPublicKey(value, parameter: parameter),
        parameter,
      );
    }, customGroup: custom);
  }

  static Uint8List _encode(BigInt value, BigInt modulus) {
    if (value <= BigInt.one || value >= modulus - BigInt.one) {
      throw ArgumentError('Key value outside the group');
    }
    return value.toBigEndianBytes();
  }

  @override
  int? get _maxInfoLength => null;

  @override
  Uint8List _peerBytes(DhPublicKey peer) {
    if (!parameter.isCompatibleWith(peer.parameter)) {
      throw ArgumentError('Expected a key in the same group', 'otherPublicKey');
    }
    return _encode(peer.value, parameter.p);
  }

  @override
  DhDirectionalKeys _keys(Uint8List send, Uint8List receive) =>
      dhDirectionalKeys(send, receive);
}
