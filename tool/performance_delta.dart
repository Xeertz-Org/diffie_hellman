import 'dart:math';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:diffie_hellman/src/utils/dh_random_generator.dart';
import 'package:diffie_hellman/src/utils/extensions.dart';

void main() {
  _benchmarkSafePrimeValidation();
  _benchmarkFixedLengthSampling();
  _benchmarkParameterLookup();
}

void _benchmarkSafePrimeValidation() {
  print('\nSafe-prime peer validation delta');
  print(
    '| Group | Iterations | Full subgroup exponentiation | Engine | Speedup | Time saved |',
  );
  print('|---|---:|---:|---:|---:|---:|');

  for (DhGroup group in const [
    DhGroup.ffdhe2048,
    DhGroup.ffdhe3072,
    DhGroup.ffdhe4096,
    DhGroup.ffdhe6144,
    DhGroup.ffdhe8192,
  ]) {
    DhParameter parameter = group.parameter;
    int iterations = _computeIterations(parameter.p.bitLength);
    List<_ExchangeFixture> fixtures = _makeFixtures(group, iterations);

    Duration before = _measure(() {
      for (_ExchangeFixture fixture in fixtures) {
        _computeWithOldSafePrimeValidation(parameter, fixture);
      }
    });
    Duration after = _measure(() {
      for (_ExchangeFixture fixture in fixtures) {
        fixture.local.computeSharedSecretBytes(fixture.peer);
      }
    });

    double beforeAvg = before.inMicroseconds / iterations;
    double afterAvg = after.inMicroseconds / iterations;
    print(
      '| ${group.name} | $iterations | ${_formatMicros(beforeAvg)} | '
      '${_formatMicros(afterAvg)} | ${(beforeAvg / afterAvg).toStringAsFixed(2)}x | '
      '${_formatMicros(beforeAvg - afterAvg)} |',
    );
  }
}

void _benchmarkFixedLengthSampling() {
  print('\nFixed-length private exponent sampling delta');
  print(
    '| Bits | Iterations | Before avg | After avg | Speedup | Time saved |',
  );
  print('|---|---:|---:|---:|---:|---:|');

  for (int bits in const [160, 224, 225, 256, 275, 320, 384, 400, 512, 640]) {
    int iterations = 5000;
    Duration before = _measure(() {
      for (int i = 0; i < iterations; i++) {
        _oldGeneratePrivateValueWithLength(bits);
      }
    });
    Duration after = _measure(() {
      for (int i = 0; i < iterations; i++) {
        DhRandomGenerator.generatePrivateValueWithLength(bits);
      }
    });

    double beforeAvg = before.inMicroseconds / iterations;
    double afterAvg = after.inMicroseconds / iterations;
    print(
      '| $bits | $iterations | ${_formatMicros(beforeAvg)} | '
      '${_formatMicros(afterAvg)} | ${(beforeAvg / afterAvg).toStringAsFixed(2)}x | '
      '${_formatMicros(beforeAvg - afterAvg)} |',
    );
  }
}

void _benchmarkParameterLookup() {
  print('\nNamed parameter lookup');
  print(
    '| Case | Iterations | Cached iterations | Eager catalog with subgroup check | Uncached lookup | '
    'Cached lookup |',
  );
  print('|---|---:|---:|---:|---:|---:|');

  _printParameterLookupCase('single g14', iterations: 100, group: DhGroup.g14);
  _printParameterLookupCase(
    'single ffdhe8192',
    iterations: 5,
    group: DhGroup.ffdhe8192,
  );
  _printParameterLookupCase('all groups', iterations: 3);
}

void _printParameterLookupCase(
  String name, {
  required int iterations,
  DhGroup? group,
}) {
  Duration beforeDuration = _measure(() {
    for (int i = 0; i < iterations; i++) {
      final catalog = {
        for (final value in DhGroup.values) value: loadGroupParameters(value),
      };
      final domains = group == null ? catalog.values : [catalog[group]!];
      for (final domain in domains) {
        if (domain.g.modPow(domain.q!, domain.p) != BigInt.one) {
          throw StateError('Invalid catalog generator');
        }
      }
    }
  });
  Duration afterUncachedDuration = _measure(() {
    for (int i = 0; i < iterations; i++) {
      if (group == null) {
        for (final value in DhGroup.values) {
          loadGroupParameters(value);
        }
      } else {
        loadGroupParameters(group);
      }
    }
  });

  if (group == null) {
    for (DhGroup value in DhGroup.values) {
      value.parameter;
    }
  } else {
    group.parameter;
  }
  const cachedIterations = 10000;
  Duration afterCachedDuration = _measure(() {
    for (int i = 0; i < cachedIterations; i++) {
      if (group == null) {
        for (DhGroup value in DhGroup.values) {
          value.parameter;
        }
      } else {
        group.parameter;
      }
    }
  });

  double beforeAvg = beforeDuration.inMicroseconds / iterations;
  double afterUncachedAvg = afterUncachedDuration.inMicroseconds / iterations;
  double afterCachedAvg = afterCachedDuration.inMicroseconds / cachedIterations;
  print(
    '| $name | $iterations | $cachedIterations | ${_formatMicros(beforeAvg)} | '
    '${_formatMicros(afterUncachedAvg)} | ${_formatMicros(afterCachedAvg)} |',
  );
}

List<_ExchangeFixture> _makeFixtures(DhGroup group, int iterations) {
  return [
    for (int i = 0; i < iterations; i++)
      _ExchangeFixture(
        DhPkcs3Engine.fromGroup(group)..generateKeyPair(),
        DhPkcs3Engine.fromGroup(group).generateKeyPair().publicKey,
      ),
  ];
}

void _computeWithOldSafePrimeValidation(
  DhParameter parameter,
  _ExchangeFixture fixture,
) {
  if (fixture.peer.value.modPow(parameter.q!, parameter.p) != BigInt.one) {
    throw StateError('Invalid fixture');
  }
  fixture.peer.value
      .modPow(fixture.local.privateKey!.value, parameter.p)
      .toBigEndianBytes(length: (parameter.p.bitLength + 7) ~/ 8);
}

BigInt _oldGeneratePrivateValueWithLength(int length) {
  Random random = Random.secure();

  BigInt lowerBound = BigInt.two.pow(length - 1);
  BigInt upperBound = BigInt.two * lowerBound;
  BigInt generated;

  do {
    generated = random.nextBigInt(length);
  } while (generated < lowerBound || generated >= upperBound);

  return generated;
}

Duration _measure(void Function() callback) {
  callback();
  Stopwatch stopwatch = Stopwatch()..start();
  callback();
  stopwatch.stop();
  return stopwatch.elapsed;
}

int _computeIterations(int bits) {
  if (bits <= 2048) {
    return 100;
  }
  if (bits <= 3072) {
    return 60;
  }
  if (bits <= 4096) {
    return 30;
  }
  if (bits <= 6144) {
    return 15;
  }
  return 8;
}

String _formatMicros(double value) {
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(3)} ms';
  }
  if (value > 0 && value < 1) return '${(value * 1000).toStringAsFixed(1)} ns';
  return '${value.toStringAsFixed(1)} us';
}

class _ExchangeFixture {
  final DhPkcs3Engine local;
  final DhPublicKey peer;

  _ExchangeFixture(this.local, this.peer);
}
