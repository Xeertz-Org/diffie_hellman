@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:diffie_hellman/src/web/module.dart';
import 'package:test/test.dart';
import 'package:web/web.dart' as web;

void main() {
  // SHA-256 of the three ASCII bytes 'abc'.
  const digest =
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

  Future<JSUint8Array?> read(String text) => readVerifiedModule(
    web.Response(Uint8List.fromList(text.codeUnits).toJS),
    web.window.crypto.subtle,
    size: 3,
    digest: digest,
  );

  test('only returns a complete module matching its pinned digest', () async {
    expect((await read('abc'))!.toDart, 'abc'.codeUnits);
    for (final content in ['abd', 'ab', 'abcd', '']) {
      expect(await read(content), isNull, reason: 'Rejected "$content"');
    }
  });
}
