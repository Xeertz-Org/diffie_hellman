import 'dart:ffi';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/native/openssl_memory.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:diffie_hellman/src/third_party/openssl_symbols.g.dart';

/// The native asset and its built-in algorithms are fixed for the isolate.
/// Resolve them lazily so finite-field operations never initialize OpenSSL.
abstract final class OpenSslProvider {
  static final _curves = _probe();

  static bool supports(EcdhCurve curve) => _curves.contains(curve);

  static void require(EcdhCurve curve) {
    if (!supports(curve)) {
      throw UnsupportedError(
        '${curve.algorithm} requires a compatible diffie_hellman_native '
        'dependency on a supported platform.',
      );
    }
  }

  static Set<EcdhCurve> _probe() {
    try {
      if (!hasRequiredSymbols) return const {};
    } on ArgumentError {
      // Dart could not resolve the asset or one of its versioned symbols.
      return const {};
    }

    // OpenSSL encodes its version as 0xMNN00PP0. Accept compatible updates
    // within the same major release, at least as new as the binding headers.
    final version = ssl.OpenSSL_version_num();
    if (version >>> 28 != ssl.OPENSSL_VERSION_MAJOR ||
        version < ssl.OPENSSL_VERSION_NUMBER) {
      return const {};
    }

    final kdf = ssl.EVP_KDF_fetch(nullptr, opensslNames.hkdf, nullptr);
    if (kdf == nullptr) {
      ssl.ERR_clear_error();
      return const {};
    }
    ssl.EVP_KDF_free(kdf);
    return {
      for (final curve in EcdhCurve.values)
        if (_hasCurve(curve)) curve,
    };
  }

  static bool _hasCurve(EcdhCurve curve) {
    if (curve == EcdhCurve.p256) {
      try {
        if (!hasEcSymbols) return false;
      } on ArgumentError {
        // RFC 7748-only assets do not export the EC parameter functions.
        return false;
      }
    }
    final name = opensslNames.algorithm(curve);
    final keys = ssl.EVP_KEYMGMT_fetch(nullptr, name, nullptr);
    final exchange = ssl.EVP_KEYEXCH_fetch(
      nullptr,
      curve == EcdhCurve.p256 ? opensslNames.ecdh : name,
      nullptr,
    );
    ssl.EVP_KEYMGMT_free(keys);
    ssl.EVP_KEYEXCH_free(exchange);
    if (keys != nullptr && exchange != nullptr) return true;
    ssl.ERR_clear_error();
    return false;
  }
}
