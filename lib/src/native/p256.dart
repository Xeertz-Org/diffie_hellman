import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:ffi/ffi.dart';

const _curve = EcdhCurve.p256;

/// OpenSSL takes the curve name for generation and one extra parameter
/// for import. The caller owns the key buffer until the operation completes.
Pointer<ssl.ossl_param_st> p256Parameters(
  Arena arena, [
  ssl.ossl_param_st? material,
]) {
  final params = arena<ssl.ossl_param_st>(material == null ? 2 : 3);
  params[0] = ssl.OSSL_PARAM_construct_utf8_string(
    opensslNames.group,
    opensslNames.p256,
    0,
  );
  if (material != null) params[1] = material;
  params[material == null ? 1 : 2] = ssl.OSSL_PARAM_construct_end();
  return params;
}

Pointer<ssl.evp_pkey_st> importP256(
  Arena arena,
  Pointer<UnsignedChar> buffer, {
  required bool private,
}) {
  final context = arena.own(
    ssl.EVP_PKEY_CTX_new_from_name(
      nullptr,
      opensslNames.algorithm(_curve),
      nullptr,
    ),
    ssl.EVP_PKEY_CTX_free,
  );
  if (ssl.EVP_PKEY_fromdata_init(context) != 1) failOpenSsl();
  if (private) {
    prepareP256Scalar(
      buffer.cast<Uint8>().asTypedList(_curve.privateKeyLength),
      Endian.host,
    );
  }
  final material = private
      ? ssl.OSSL_PARAM_construct_BN(
          opensslNames.privateKey,
          buffer,
          _curve.privateKeyLength,
        )
      : ssl.OSSL_PARAM_construct_octet_string(
          opensslNames.publicKey,
          buffer.cast(),
          _curve.publicKeyLength,
        );
  final key = arena<Pointer<ssl.evp_pkey_st>>();
  final selection = private ? ssl.EVP_PKEY_KEYPAIR : ssl.EVP_PKEY_PUBLIC_KEY;
  if (ssl.EVP_PKEY_fromdata(
        context,
        key,
        selection,
        p256Parameters(arena, material),
      ) !=
      1) {
    ssl.EVP_PKEY_free(key.value);
    if (private) failOpenSsl();
    ssl.ERR_clear_error();
    throw ArgumentError('Invalid peer public key', 'otherPublicKey');
  }
  return key.value;
}
