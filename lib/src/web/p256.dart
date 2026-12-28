import 'dart:typed_data';

import 'package:diffie_hellman/src/groups/ecdh_curve.dart';
import 'package:diffie_hellman/src/web/openssl_memory.dart';

const _curve = EcdhCurve.p256;
const publicKeyParameter = 'pub';

/// Name the EC group and reserve one extra parameter for key imports.
int p256Parameters(WasmArena arena, {bool importing = false}) {
  final ssl = arena.ssl;
  final stride = ssl.parameterSize();
  final end = importing ? 2 : 1;
  final params = arena.allocate((end + 1) * stride);
  ssl.utf8String(params, arena.name('group'), arena.name(_curve.algorithm), 0);
  ssl.end(params + end * stride);
  return params;
}

int importP256(WasmArena arena, int buffer, {required bool private}) {
  final ssl = arena.ssl;
  final context = arena.own(
    ssl.newKeyContext(0, arena.name(_curve.keyManagement), 0),
    (ssl, pointer) => ssl.freeKeyContext(pointer),
  );
  if (ssl.initImport(context) != 1) arena.fail();
  final params = p256Parameters(arena, importing: true);
  final material = params + ssl.parameterSize();
  if (private) {
    prepareP256Scalar(
      arena.view(buffer, _curve.privateKeyLength),
      Endian.little,
    );
    ssl.bigNumber(
      material,
      arena.name('priv'),
      buffer,
      _curve.privateKeyLength,
    );
  } else {
    ssl.octets(
      material,
      arena.name(publicKeyParameter),
      buffer,
      _curve.publicKeyLength,
    );
  }
  final key = arena.word(0);
  final selection = private ? ssl.keyPairSelection() : ssl.publicKeySelection();
  if (ssl.importKey(context, key, selection, params) != 1) {
    ssl.freeKey(arena.read(key));
    if (private) arena.fail();
    ssl.clearError();
    throw ArgumentError('Invalid peer public key', 'otherPublicKey');
  }
  return arena.read(key);
}
