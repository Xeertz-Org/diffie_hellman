@TestOn('vm')
library;

import 'dart:isolate';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  test('only the public key can cross the owning isolate boundary', () async {
    final session = await DhSession.generate(DhGroup.ffdhe2048);
    addTearDown(session.dispose);
    final port = ReceivePort();
    addTearDown(port.close);
    expect(() => port.sendPort.send(session), throwsArgumentError);
    port.sendPort.send(session.publicKey);
    expect(await port.first, session.publicKey);
  });
}
