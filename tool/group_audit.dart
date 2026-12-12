// ignore_for_file: deprecated_member_use_from_same_package

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';

void main(List<String> arguments) {
  final requestedIterations = arguments.isEmpty
      ? null
      : int.tryParse(arguments.first);
  if (arguments.length > 1 ||
      (arguments.isNotEmpty &&
          (requestedIterations == null || requestedIterations < 1))) {
    stderr.writeln(
      'Usage: dart run tool/group_audit.dart [positive iteration count]',
    );
    exitCode = 64;
    return;
  }

  print(
    '| Group | Status | p bits | q bits | l bits | p = 2q + 1 | Iterations | '
    'generateKeyPair avg | computeSharedSecretBytes avg | X9.42 | '
    'Small-order check | Validation |',
  );
  print('|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|---|');

  for (DhGroup group in DhGroup.values) {
    GroupAuditResult result = auditGroup(
      group,
      iterations: requestedIterations ?? defaultIterations(group.parameter),
    );
    print(result.toMarkdownRow());
    if (!result.validationPassed) exitCode = 1;
  }
}

GroupAuditResult auditGroup(DhGroup group, {required int iterations}) {
  DhParameter parameter = group.parameter;
  bool safePrime =
      parameter.q != null &&
      parameter.q == (parameter.p - BigInt.one) ~/ BigInt.two;
  bool subgroupValid =
      parameter.q == null ||
      parameter.g.modPow(parameter.q!, parameter.p) == BigInt.one;

  int generateMicros = 0;
  int computeMicros = 0;
  bool agreement = true;
  bool fixedWidth = true;
  bool publicKeysValid = true;

  for (int i = 0; i < iterations; i++) {
    DhPkcs3Engine alice = DhPkcs3Engine.fromGroup(group);
    DhPkcs3Engine bob = DhPkcs3Engine.fromGroup(group);

    Stopwatch stopwatch = Stopwatch()..start();
    alice.generateKeyPair();
    stopwatch.stop();
    generateMicros += stopwatch.elapsedMicroseconds;

    stopwatch
      ..reset()
      ..start();
    bob.generateKeyPair();
    stopwatch.stop();
    generateMicros += stopwatch.elapsedMicroseconds;

    publicKeysValid =
        publicKeysValid &&
        _isValidPublicKey(alice.publicKey!, parameter) &&
        _isValidPublicKey(bob.publicKey!, parameter);

    stopwatch
      ..reset()
      ..start();
    Uint8List aliceSecret = alice.computeSharedSecretBytes(bob.publicKey!);
    stopwatch.stop();
    computeMicros += stopwatch.elapsedMicroseconds;

    stopwatch
      ..reset()
      ..start();
    Uint8List bobSecret = bob.computeSharedSecretBytes(alice.publicKey!);
    stopwatch.stop();
    computeMicros += stopwatch.elapsedMicroseconds;

    agreement = agreement && _sameBytes(aliceSecret, bobSecret);
    fixedWidth =
        fixedWidth && aliceSecret.length == (parameter.p.bitLength + 7) >> 3;
  }

  bool invalidValuesRejected = _invalidPeerValuesRejected(group);
  bool? subgroupAttackRejected = _subgroupAttackRejected(group);
  bool hkdfAgreement = _hkdfAgreement(group);
  bool x942RoundTrip = _x942RoundTrip(group);

  return GroupAuditResult(
    group: group,
    status: _securityStatus(group),
    pBits: parameter.p.bitLength,
    qBits: parameter.q?.bitLength,
    lBits: parameter.l,
    safePrime: safePrime,
    iterations: iterations,
    generateAverageMicros: generateMicros / (iterations * 2),
    computeAverageMicros: computeMicros / (iterations * 2),
    validationPassed:
        subgroupValid &&
        agreement &&
        fixedWidth &&
        publicKeysValid &&
        invalidValuesRejected &&
        subgroupAttackRejected != false &&
        hkdfAgreement &&
        x942RoundTrip,
    x942RoundTrip: x942RoundTrip,
    smallOrderRejected: subgroupAttackRejected,
  );
}

int defaultIterations(DhParameter parameter) {
  int bits = parameter.p.bitLength;
  if (bits <= 2048) {
    return 30;
  }
  if (bits <= 3072) {
    return 20;
  }
  if (bits <= 4096) {
    return 10;
  }
  if (bits <= 6144) {
    return 5;
  }
  return 3;
}

bool _isValidPublicKey(DhPublicKey publicKey, DhParameter parameter) {
  BigInt value = publicKey.value;
  if (value <= BigInt.one || value >= parameter.p - BigInt.one) {
    return false;
  }
  return parameter.q == null ||
      value.modPow(parameter.q!, parameter.p) == BigInt.one;
}

bool _invalidPeerValuesRejected(DhGroup group) {
  DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(group)..generateKeyPair();
  DhParameter parameter = engine.parameter;
  for (BigInt value in [
    BigInt.zero,
    BigInt.one,
    parameter.p - BigInt.one,
    parameter.p,
    parameter.p + BigInt.one,
  ]) {
    try {
      engine.computeSharedSecretBytes(DhPublicKey(value, parameter: parameter));
      return false;
    } on ArgumentError {
      // Expected.
    }
  }
  return true;
}

bool? _subgroupAttackRejected(DhGroup group) {
  DhParameter parameter = group.parameter;
  if (parameter.q == null ||
      (parameter.p - BigInt.one) ~/ parameter.q! <= BigInt.two) {
    return null;
  }
  BigInt? smallOrderElement = _findSmallOrderElement(parameter);
  if (smallOrderElement == null) {
    return false;
  }

  DhPkcs3Engine engine = DhPkcs3Engine.fromGroup(group)..generateKeyPair();
  try {
    engine.computeSharedSecretBytes(
      DhPublicKey(smallOrderElement, parameter: parameter),
    );
    return false;
  } on ArgumentError {
    return true;
  }
}

BigInt? _findSmallOrderElement(DhParameter parameter) {
  if (parameter.q == null) {
    return null;
  }
  BigInt cofactor = (parameter.p - BigInt.one) ~/ parameter.q!;
  if (cofactor <= BigInt.two) {
    return null;
  }

  for (int order = 2; order <= 257; order++) {
    BigInt orderValue = BigInt.from(order);
    if (cofactor % orderValue != BigInt.zero) {
      continue;
    }
    for (
      BigInt base = BigInt.two;
      base < BigInt.from(100);
      base += BigInt.one
    ) {
      BigInt candidate = base.modPow(
        (parameter.p - BigInt.one) ~/ orderValue,
        parameter.p,
      );
      if (candidate > BigInt.one &&
          candidate < parameter.p - BigInt.one &&
          candidate.modPow(orderValue, parameter.p) == BigInt.one) {
        return candidate;
      }
    }
  }
  return null;
}

bool _hkdfAgreement(DhGroup group) {
  DhPkcs3Engine alice = DhPkcs3Engine.fromGroup(group)..generateKeyPair();
  DhPkcs3Engine bob = DhPkcs3Engine.fromGroup(group)..generateKeyPair();
  Uint8List salt = Uint8List.fromList(utf8.encode('group-audit'));
  List<int> info = utf8.encode(group.name);

  Uint8List aliceKey = alice.deriveKey(bob.publicKey!, salt: salt, info: info);
  Uint8List bobKey = bob.deriveKey(alice.publicKey!, salt: salt, info: info);
  return _sameBytes(aliceKey, bobKey);
}

bool _x942RoundTrip(DhGroup group) {
  DhParameter parameter = group.parameter;
  DhPublicKey publicKey = DhPublicKey(BigInt.from(8), parameter: parameter);
  DhPrivateKey privateKey = DhPrivateKey(BigInt.from(7), parameter: parameter);

  return publicKey.supportsEncoding(DhKeyEncoding.x942) &&
      privateKey.supportsEncoding(DhKeyEncoding.x942) &&
      DhPublicKey.fromPem(publicKey.toPem(encoding: DhKeyEncoding.x942)) ==
          DhPublicKey(
            publicKey.value,
            parameter: parameter.copyWith(clearL: true),
          ) &&
      DhPrivateKey.fromPem(privateKey.toPem(encoding: DhKeyEncoding.x942)) ==
          DhPrivateKey(
            privateKey.value,
            parameter: parameter.copyWith(clearL: true),
          );
}

bool _sameBytes(List<int> left, List<int> right) {
  if (left.length != right.length) {
    return false;
  }
  int difference = 0;
  for (int i = 0; i < left.length; i++) {
    difference |= left[i] ^ right[i];
  }
  return difference == 0;
}

String _securityStatus(DhGroup group) {
  switch (group) {
    case DhGroup.g1:
      return 'broken';
    case DhGroup.g2:
      return 'obsolete';
    case DhGroup.g5:
      return 'legacy';
    case DhGroup.g14:
      return 'compat-112';
    case DhGroup.g15:
      return 'modern-128';
    case DhGroup.g16:
      return 'strong-152';
    case DhGroup.g17:
      return 'strong-176';
    case DhGroup.g18:
      return 'strong-200';
    case DhGroup.g22:
      return 'deprecated';
    case DhGroup.g23:
    case DhGroup.g24:
      return 'discouraged';
    case DhGroup.ffdhe2048:
      return 'ffdhe-103';
    case DhGroup.ffdhe3072:
      return 'ffdhe-125';
    case DhGroup.ffdhe4096:
      return 'ffdhe-150';
    case DhGroup.ffdhe6144:
      return 'ffdhe-175';
    case DhGroup.ffdhe8192:
      return 'ffdhe-192';
  }
}

class GroupAuditResult {
  final DhGroup group;
  final String status;
  final int pBits;
  final int? qBits;
  final int? lBits;
  final bool safePrime;
  final int iterations;
  final double generateAverageMicros;
  final double computeAverageMicros;
  final bool x942RoundTrip;
  final bool? smallOrderRejected;
  final bool validationPassed;

  GroupAuditResult({
    required this.group,
    required this.status,
    required this.pBits,
    required this.qBits,
    required this.lBits,
    required this.safePrime,
    required this.iterations,
    required this.generateAverageMicros,
    required this.computeAverageMicros,
    required this.x942RoundTrip,
    required this.smallOrderRejected,
    required this.validationPassed,
  });

  String toMarkdownRow() =>
      '| ${group.name} | $status | $pBits | ${qBits ?? '-'} | '
      '${lBits ?? '-'} | ${safePrime ? 'yes' : 'no'} | $iterations | '
      '${_formatMicros(generateAverageMicros)} | '
      '${_formatMicros(computeAverageMicros)} | '
      '${x942RoundTrip ? 'pass' : 'fail'} | '
      '${switch (smallOrderRejected) {
        null => 'n/a',
        true => 'pass',
        false => 'fail',
      }} | '
      '${validationPassed ? 'pass' : 'fail'} |';
}

String _formatMicros(double value) {
  if (value >= 1000) {
    return '${(value / 1000).toStringAsFixed(2)} ms';
  }
  return '${value.toStringAsFixed(0)} us';
}
