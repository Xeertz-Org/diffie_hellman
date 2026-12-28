import 'dart:js_interop';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/web/openssl.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';

/// A module is installed explicitly by the worker after integrity verification.
/// Importing the Dart library on the page never discovers or loads a module.
abstract final class OpenSslProvider {
  static OpenSsl? _module;
  static Set<EcdhCurve> _curves = const {};
  static const hkdf = 'HKDF-SHA256';

  static void initialize(JSObject module) {
    if (_module != null) throw StateError('OpenSSL is already initialized');
    final ssl = OpenSsl(module);
    if (ssl.version() != ssl.headerVersion() || ssl.parameterSize() <= 0) {
      throw UnsupportedError('Incompatible OpenSSL module');
    }
    _curves = WasmArena.using(ssl, (arena) {
      final kdf = ssl.fetchKdf(0, arena.name(hkdf), 0);
      if (kdf == 0) {
        ssl.clearError();
        return const <EcdhCurve>{};
      }
      ssl.freeKdf(kdf);
      return {
        for (final curve in EcdhCurve.values)
          if (_hasCurve(arena, curve)) curve,
      };
    });
    _module = ssl;
  }

  static bool supports(EcdhCurve curve) => _curves.contains(curve);

  static OpenSsl require(EcdhCurve curve) {
    if (!supports(curve)) {
      throw UnsupportedError(
        '${curve.algorithm} is unavailable on this platform.',
      );
    }
    return _module!;
  }

  static bool _hasCurve(WasmArena arena, EcdhCurve curve) {
    final ssl = arena.ssl;
    final name = arena.name(curve.keyManagement);
    final keys = ssl.fetchKeyManagement(0, name, 0);
    final exchange = ssl.fetchExchange(0, arena.name(curve.keyExchange), 0);
    ssl.freeKeyManagement(keys);
    ssl.freeExchange(exchange);
    if (keys != 0 && exchange != 0) return true;
    ssl.clearError();
    return false;
  }
}
