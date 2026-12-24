// ignore_for_file: deprecated_member_use_from_same_package

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:diffie_hellman/src/groups/dh_groups.dart';
import 'package:test/test.dart';

void main() {
  group('Test getParameter', () {
    test('DhGroup.g1', () {
      BigInt p = BigInt.parse(g1P, radix: 16);
      expect(
        DhGroup.g1.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 160,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g2', () {
      BigInt p = BigInt.parse(g2P, radix: 16);
      expect(
        DhGroup.g2.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 160,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g5', () {
      BigInt p = BigInt.parse(g5P, radix: 16);
      expect(
        DhGroup.g5.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 240,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g14', () {
      BigInt p = BigInt.parse(g14P, radix: 16);
      expect(
        DhGroup.g14.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 320,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g15', () {
      BigInt p = BigInt.parse(g15P, radix: 16);
      expect(
        DhGroup.g15.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 384,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g16', () {
      BigInt p = BigInt.parse(g16P, radix: 16);
      expect(
        DhGroup.g16.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 480,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g17', () {
      BigInt p = BigInt.parse(g17P, radix: 16);
      expect(
        DhGroup.g17.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 512,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g18', () {
      BigInt p = BigInt.parse(g18P, radix: 16);
      expect(
        DhGroup.g18.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 640,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.g22', () {
      expect(
        DhGroup.g22.parameter,
        DhParameter(
          p: BigInt.parse(g22P, radix: 16),
          g: BigInt.parse(g22G, radix: 16),
          q: BigInt.parse(g22Q, radix: 16),
        ),
      );
    });
    test('DhGroup.g23', () {
      expect(
        DhGroup.g23.parameter,
        DhParameter(
          p: BigInt.parse(g23P, radix: 16),
          g: BigInt.parse(g23G, radix: 16),
          q: BigInt.parse(g23Q, radix: 16),
        ),
      );
    });
    test('DhGroup.g24', () {
      expect(
        DhGroup.g24.parameter,
        DhParameter(
          p: BigInt.parse(g24P, radix: 16),
          g: BigInt.parse(g24G, radix: 16),
          q: BigInt.parse(g24Q, radix: 16),
        ),
      );
    });
    test('DhGroup.ffdhe2048', () {
      BigInt p = BigInt.parse(ffdhe2048P, radix: 16);
      expect(
        DhGroup.ffdhe2048.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 225,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.ffdhe3072', () {
      BigInt p = BigInt.parse(ffdhe3072P, radix: 16);
      expect(
        DhGroup.ffdhe3072.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 275,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.ffdhe4096', () {
      BigInt p = BigInt.parse(ffdhe4096P, radix: 16);
      expect(
        DhGroup.ffdhe4096.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 325,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.ffdhe6144', () {
      BigInt p = BigInt.parse(ffdhe6144P, radix: 16);
      expect(
        DhGroup.ffdhe6144.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 375,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
    test('DhGroup.ffdhe8192', () {
      BigInt p = BigInt.parse(ffdhe8192P, radix: 16);
      expect(
        DhGroup.ffdhe8192.parameter,
        DhParameter(
          p: p,
          g: BigInt.two,
          l: 400,
          q: (p - BigInt.one) ~/ BigInt.two,
        ),
      );
    });
  });

  group('Test safe-prime parameters', () {
    for (var entry in {
      DhGroup.g1: 768,
      DhGroup.g2: 1024,
      DhGroup.g5: 1536,
      DhGroup.g14: 2048,
      DhGroup.g15: 3072,
      DhGroup.g16: 4096,
      DhGroup.g17: 6144,
      DhGroup.g18: 8192,
      DhGroup.ffdhe2048: 2048,
      DhGroup.ffdhe3072: 3072,
      DhGroup.ffdhe4096: 4096,
      DhGroup.ffdhe6144: 6144,
      DhGroup.ffdhe8192: 8192,
    }.entries) {
      test('${entry.key} is a safe-prime group', () {
        DhParameter parameter = entry.key.parameter;

        expect(parameter.p.bitLength, entry.value);
        expect(parameter.q, (parameter.p - BigInt.one) ~/ BigInt.two);
        expect(parameter.g.modPow(parameter.q!, parameter.p), BigInt.one);
      });
    }
  });
}
