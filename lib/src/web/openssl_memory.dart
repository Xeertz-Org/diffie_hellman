import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/src/utils/bytes.dart';
import 'package:diffie_hellman/src/web/openssl.dart';

/// Owns the temporary allocations of one synchronous key operation.
final class WasmArena {
  final OpenSsl ssl;
  final _releases = <void Function()>[];

  WasmArena._(this.ssl);

  static T using<T>(OpenSsl ssl, T Function(WasmArena arena) action) {
    final arena = WasmArena._(ssl);
    try {
      return action(arena);
    } finally {
      for (final release in arena._releases.reversed) {
        release();
      }
    }
  }

  int own(int pointer, void Function(OpenSsl, int) release) {
    if (pointer == 0) fail();
    _releases.add(() => release(ssl, pointer));
    return pointer;
  }

  int allocate(int length) {
    // Limit counts before passing them to a wasm32 function.
    if (length < 0 || length > 0x7fffffff) fail();
    final pointer = ssl.allocate(length == 0 ? 1 : length);
    if (pointer == 0) fail();
    _releases.add(() {
      ssl.cleanse(pointer, length);
      ssl.free(pointer);
    });
    return pointer;
  }

  // Any call into OpenSSL may grow memory and detach earlier heap views.
  Uint8List view(int pointer, int length) =>
      Uint8List.sublistView(ssl.heap.toDart, pointer, pointer + length);

  int bytes(Uint8List input) {
    final pointer = allocate(input.length);
    view(pointer, input.length).setAll(0, input);
    return pointer;
  }

  int privateBytes(List<int> input, int length) {
    if (input is Uint8List) return bytes(input);
    // A user-defined list getter may re-enter OpenSSL and detach the heap.
    final copy = Uint8List(length);
    try {
      copyBytes(input, copy, 'bytes');
      return bytes(copy);
    } finally {
      copy.fillRange(0, length, 0);
    }
  }

  /// OpenSSL algorithm and parameter names are ASCII constants.
  int name(String value) {
    final pointer = allocate(value.length + 1);
    view(pointer, value.length + 1)
      ..setAll(0, value.codeUnits)
      ..[value.length] = 0;
    return pointer;
  }

  // A pointer, int and size_t are all little-endian 32-bit words in wasm32.
  int word(int value) {
    final pointer = allocate(Uint32List.bytesPerElement);
    _data(pointer).setUint32(0, value, Endian.little);
    return pointer;
  }

  int read(int pointer) => _data(pointer).getUint32(0, Endian.little);

  ByteData _data(int pointer) =>
      ByteData.sublistView(view(pointer, Uint32List.bytesPerElement));

  Never fail() {
    ssl.clearError();
    throw StateError('OpenSSL could not complete the key operation');
  }
}
