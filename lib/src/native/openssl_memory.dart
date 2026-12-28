import 'dart:ffi';
import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/third_party/openssl.g.dart' as ssl;
import 'package:ffi/ffi.dart';

/// Immutable OpenSSL names live for the isolate, never with an individual key.
final opensslNames = OpenSslNames();

final class OpenSslNames implements Finalizable {
  static final _free = NativeFinalizer(malloc.nativeFree);

  late final _algorithms = {
    for (final curve in EcdhCurve.values) curve: _name(curve.keyManagement),
  };
  late final ecdh = _name(EcdhCurve.p256.keyExchange);
  late final group = _name(ssl.OSSL_PKEY_PARAM_GROUP_NAME);
  late final p256 = _name(EcdhCurve.p256.algorithm);
  late final privateKey = _name(ssl.OSSL_PKEY_PARAM_PRIV_KEY);
  late final publicKey = _name(ssl.OSSL_PKEY_PARAM_PUB_KEY);
  late final hkdf = _name(ssl.OSSL_KDF_NAME_HKDF_SHA256);
  late final salt = _name(ssl.OSSL_KDF_PARAM_SALT);
  late final key = _name(ssl.OSSL_KDF_PARAM_KEY);
  late final mode = _name(ssl.OSSL_KDF_PARAM_MODE);
  late final info = _name(ssl.OSSL_KDF_PARAM_INFO);

  Pointer<Char> algorithm(EcdhCurve curve) => _algorithms[curve]!;

  Pointer<Char> _name(String value) {
    final pointer = value.toNativeUtf8();
    _free.attach(this, pointer.cast());
    return pointer.cast();
  }
}

/// Native resources for a single synchronous operation.
extension OpenSslMemory on Arena {
  Pointer<UnsignedChar> bytes(Uint8List input) {
    final buffer = this<Uint8>(input.isEmpty ? 1 : input.length);
    buffer.asTypedList(input.length).setAll(0, input);
    return buffer.cast();
  }

  /// Erase secrets on every exit path, before the arena frees its buffers.
  Pointer<UnsignedChar> secret(int length) {
    final buffer = this<Uint8>(length);
    onReleaseAll(() => ssl.OPENSSL_cleanse(buffer.cast(), length));
    return buffer.cast();
  }

  Pointer<T> own<T extends NativeType>(
    Pointer<T> handle,
    void Function(Pointer<T>) release,
  ) {
    if (handle == nullptr) failOpenSsl();
    onReleaseAll(() => release(handle));
    return handle;
  }
}

Never failOpenSsl() {
  ssl.ERR_clear_error();
  throw StateError('OpenSSL could not complete the key operation');
}
