import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/keys/ecdh_public_key.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:diffie_hellman/src/utils/bytes.dart';
import 'package:ffi/ffi.dart';

typedef DerivedKeys = ({Uint8List first, Uint8List? second});

/// One OpenSSL HKDF context per agreement. Neither the raw shared secret nor
/// the extraction result is copied to the Dart heap.
final class HkdfSha256 {
  static const _digestLength = 32;

  final Arena _arena;
  final Uint8List _first;
  final Uint8List _second;
  final Pointer<ssl.evp_kdf_ctx_st> _context;
  final Pointer<ssl.ossl_param_st> _parameters;

  factory HkdfSha256(Arena arena, EcdhPublicKey local, EcdhPublicKey peer) {
    final algorithm = arena.own(
      ssl.EVP_KDF_fetch(nullptr, opensslNames.hkdf, nullptr),
      ssl.EVP_KDF_free,
    );
    final context = arena.own(
      ssl.EVP_KDF_CTX_new(algorithm),
      ssl.EVP_KDF_CTX_free,
    );
    final a = local.bytes;
    final b = peer.bytes;
    return compareBytes(a, b) <= 0
        ? HkdfSha256._(arena, a, b, context)
        : HkdfSha256._(arena, b, a, context);
  }

  HkdfSha256._(Arena arena, this._first, this._second, this._context)
    : _arena = arena,
      _parameters = arena<ssl.ossl_param_st>(4) {
    _parameters[3] = ssl.OSSL_PARAM_construct_end();
  }

  DerivedKeys derive(
    Pointer<UnsignedChar> shared, {
    required int sharedLength,
    required Uint8List salt,
    required Uint8List info,
    Uint8List? secondInfo,
    required int length,
  }) {
    _parameters[0] = _key(shared, sharedLength);
    _parameters[1] = ssl.OSSL_PARAM_construct_octet_string(
      opensslNames.salt,
      _arena.bytes(salt).cast(),
      salt.length,
    );

    Pointer<UnsignedChar>? second;
    if (secondInfo != null) {
      // Extract once, then expand the same pseudorandom key twice.
      _parameters[2] = _mode(ssl.EVP_KDF_HKDF_MODE_EXTRACT_ONLY);
      final extracted = _run(_digestLength);
      _parameters[0] = _key(extracted, _digestLength);
      _parameters[1] = _mode(ssl.EVP_KDF_HKDF_MODE_EXPAND_ONLY);
      second = _expand(secondInfo, length);
    }
    final first = _expand(info, length);
    return (
      first: Uint8List.fromList(first.cast<Uint8>().asTypedList(length)),
      second: second == null
          ? null
          : Uint8List.fromList(second.cast<Uint8>().asTypedList(length)),
    );
  }

  ssl.ossl_param_st _key(Pointer<UnsignedChar> key, int length) =>
      ssl.OSSL_PARAM_construct_octet_string(
        opensslNames.key,
        key.cast(),
        length,
      );

  ssl.ossl_param_st _mode(int mode) => ssl.OSSL_PARAM_construct_int(
    opensslNames.mode,
    _arena<Int>()..value = mode,
  );

  Pointer<UnsignedChar> _expand(Uint8List label, int length) {
    final size = _first.length + _second.length + label.length;
    final info = _arena<Uint8>(size);
    info.asTypedList(size)
      ..setAll(0, _first)
      ..setAll(_first.length, _second)
      ..setAll(_first.length + _second.length, label);
    _parameters[2] = ssl.OSSL_PARAM_construct_octet_string(
      opensslNames.info,
      info.cast(),
      size,
    );
    return _run(length);
  }

  Pointer<UnsignedChar> _run(int length) {
    final output = _arena.secret(length);
    if (ssl.EVP_KDF_derive(_context, output, length, _parameters) != 1) {
      failOpenSsl();
    }
    return output;
  }
}
