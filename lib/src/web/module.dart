import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Returns only a complete module matching the worker's pinned SHA-256.
Future<JSUint8Array?> readVerifiedModule(
  web.Response response,
  web.SubtleCrypto crypto, {
  required int size,
  required String digest,
}) async {
  if (!response.ok) throw StateError('Missing module');
  final body = response.body;
  if (size <= 0 || body == null) return null;
  // Content-Length may be absent or describe the compressed response.
  // Bound the decoded bytes even if a server returns the wrong resource.
  final data = Uint8List(size);
  final reader = body.getReader() as web.ReadableStreamDefaultReader;
  var offset = 0;
  try {
    while (true) {
      final chunk = await reader.read().toDart;
      if (chunk.done) break;
      final part = (chunk.value as JSUint8Array).toDart;
      if (part.length > data.length - offset) {
        await reader.cancel().toDart;
        return null;
      }
      data.setAll(offset, part);
      offset += part.length;
    }
  } finally {
    reader.releaseLock();
  }
  if (offset != size) return null;
  final bytes = data.toJS;
  final hash = await crypto.digest('SHA-256'.toJS, bytes).toDart;
  final actual = (hash as JSArrayBuffer).toDart
      .asUint8List()
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return actual == digest ? bytes : null;
}
