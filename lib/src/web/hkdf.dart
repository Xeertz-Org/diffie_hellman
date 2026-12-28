import 'dart:typed_data';

import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/utils/bytes.dart';
import 'package:diffie_hellman/src/web/openssl.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';
import 'package:diffie_hellman/src/web/openssl_provider.dart';

typedef DerivedKeys = ({Uint8List first, Uint8List? second});

/// The shared secret and HKDF extraction result stay in WebAssembly.
final class HkdfSha256 {
  static const _digestLength = 32;

  final WasmArena _arena;
  final Uint8List _first;
  final Uint8List _second;
  final int _context;
  final int _stride;
  final int _parameters;
  OpenSsl get _ssl => _arena.ssl;

  factory HkdfSha256(WasmArena arena, EcdhPublicKey local, EcdhPublicKey peer) {
    final ssl = arena.ssl;
    final algorithm = arena.own(
      ssl.fetchKdf(0, arena.name(OpenSslProvider.hkdf), 0),
      (ssl, pointer) => ssl.freeKdf(pointer),
    );
    final context = arena.own(
      ssl.newKdfContext(algorithm),
      (ssl, pointer) => ssl.freeKdfContext(pointer),
    );
    final a = local.bytes;
    final b = peer.bytes;
    return compareBytes(a, b) <= 0
        ? HkdfSha256._(arena, a, b, context, ssl.parameterSize())
        : HkdfSha256._(arena, b, a, context, ssl.parameterSize());
  }

  HkdfSha256._(
    this._arena,
    this._first,
    this._second,
    this._context,
    this._stride,
  ) : _parameters = _arena.allocate(4 * _stride) {
    _ssl.end(_parameter(3));
  }

  int _parameter(int index) => _parameters + index * _stride;

  DerivedKeys derive(
    int shared, {
    required int sharedLength,
    required Uint8List salt,
    required Uint8List info,
    Uint8List? secondInfo,
    required int length,
  }) {
    final key = _arena.name('key');
    _ssl.octets(_parameter(0), key, shared, sharedLength);
    _ssl.octets(
      _parameter(1),
      _arena.name('salt'),
      _arena.bytes(salt),
      salt.length,
    );

    int? second;
    if (secondInfo != null) {
      // Extract once, then expand the same pseudorandom key twice.
      final mode = _arena.name('mode');
      _ssl.integer(_parameter(2), mode, _arena.word(_ssl.extractOnly()));
      final extracted = _run(_digestLength);
      _ssl.octets(_parameter(0), key, extracted, _digestLength);
      _ssl.integer(_parameter(1), mode, _arena.word(_ssl.expandOnly()));
      second = _expand(secondInfo, length);
    }
    final first = _expand(info, length);
    return (
      first: Uint8List.fromList(_arena.view(first, length)),
      second: second == null
          ? null
          : Uint8List.fromList(_arena.view(second, length)),
    );
  }

  int _expand(Uint8List label, int length) {
    final size = _first.length + _second.length + label.length;
    final info = _arena.allocate(size);
    _arena.view(info, size)
      ..setAll(0, _first)
      ..setAll(_first.length, _second)
      ..setAll(_first.length + _second.length, label);
    _ssl.octets(_parameter(2), _arena.name('info'), info, size);
    return _run(length);
  }

  int _run(int length) {
    final output = _arena.allocate(length);
    if (_ssl.derive(_context, output, length, _parameters) != 1) _arena.fail();
    return output;
  }
}
