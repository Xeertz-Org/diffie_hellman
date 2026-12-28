import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

import '../test/fixtures/ecdh_vectors.dart';

const _iterations = 128;
const _samples = 15;

void main(List<String> arguments) {
  final raw = arguments.contains('--raw');
  if (raw) {
    print('curve,operation,sample,iterations,microseconds_per_operation');
  } else {
    print('Median warm time, $_samples samples of $_iterations operations.');
    print('| Curve | Operation | Microseconds per operation |');
    print('|---|---|---:|');
  }
  for (final vector in vectors) {
    final curve = vector.curve;
    final alice = EcdhEngine.fromPrivateKeyBytes(
      hex(vector.alice),
      curve: curve,
    );
    try {
      final peer = EcdhPublicKey.fromBytes(hex(vector.bobPublic), curve: curve);
      final salt = hex('000102030405060708090a0b0c');
      final send = hex('f0f1f2f3f4f5f6f7f8f9');
      final receive = hex('00ff');

      Uint8List single(Uint8List info) =>
          alice.deriveKey(peer, salt: salt, info: info);
      EcdhDirectionalKeys both() => alice.deriveDirectionalKeys(
        peer,
        salt: salt,
        sendInfo: send,
        receiveInfo: receive,
      );

      final expected = both();
      _check(expected.send, hex(vector.forward).sublist(0, 32));
      _check(expected.receive, hex(vector.backward).sublist(0, 32));
      _check(single(send), expected.send);
      _check(single(receive), expected.receive);

      _measure(curve.algorithm, {
        'generate and dispose': () => EcdhEngine.generate(curve).dispose(),
        'deriveKey': () => single(send),
        'deriveDirectionalKeys': both,
        'two deriveKey calls': () {
          single(send);
          single(receive);
        },
      }, raw);
    } finally {
      alice.dispose();
    }
  }
}

void _check(Uint8List actual, Uint8List expected) {
  if (actual.length != expected.length ||
      actual.indexed.any((item) => item.$2 != expected[item.$1])) {
    throw StateError('Unexpected key derivation result.');
  }
}

void _measure(String curve, Map<String, void Function()> operations, bool raw) {
  final samples = {for (final name in operations.keys) name: <double>[]};
  final order = operations.keys.toList();
  // Warm up outside the sample set and alternate order to limit timing bias.
  for (var round = -2; round < _samples; round++) {
    for (final name in round.isEven ? order : order.reversed) {
      final run = operations[name]!;
      final timer = Stopwatch()..start();
      for (var i = 0; i < _iterations; i++) {
        run();
      }
      timer.stop();
      if (round < 0) continue;
      final micros = timer.elapsedTicks * 1e6 / timer.frequency / _iterations;
      samples[name]!.add(micros);
      if (raw) print('$curve,$name,$round,$_iterations,$micros');
    }
  }
  if (raw) return;
  for (final entry in samples.entries) {
    final sorted = entry.value..sort();
    final median = sorted[sorted.length ~/ 2];
    print('| $curve | ${entry.key} | ${median.toStringAsFixed(2)} |');
  }
}
