import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

void main() {
  test('Test getters - null length', () {
    DhParameter dhParameterSpec = DhParameter(
      p: BigInt.from(23),
      g: BigInt.from(5),
    );
    expect(dhParameterSpec.p, BigInt.from(23));
    expect(dhParameterSpec.g, BigInt.from(5));
    expect(dhParameterSpec.l, null);
    expect(dhParameterSpec.q, null);
  });
  test('Test getters - length', () {
    DhParameter dhParameterSpec = DhParameter(
      p: BigInt.from(23),
      g: BigInt.two,
      l: 4,
      q: BigInt.from(11),
    );
    expect(dhParameterSpec.p, BigInt.from(23));
    expect(dhParameterSpec.g, BigInt.two);
    expect(dhParameterSpec.l, 4);
    expect(dhParameterSpec.q, BigInt.from(11));
  });

  group('Test validation', () {
    test('structural errors', () {
      expect(
        () => DhParameter(p: BigInt.from(23), g: BigInt.two, l: 1),
        throwsArgumentError,
      );
      expect(
        () => DhParameter(p: BigInt.two, g: BigInt.two),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DhParameter(p: BigInt.from(22), g: BigInt.two),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DhParameter(p: BigInt.from(23), g: BigInt.one),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DhParameter(p: BigInt.from(23), g: BigInt.from(5), l: 6),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DhParameter(
          p: BigInt.from(23),
          g: BigInt.from(5),
          q: BigInt.from(11),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DhParameter(
          p: BigInt.from(23),
          g: BigInt.two,
          l: 5,
          q: BigInt.from(11),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('validated rejects composite p', () {
      expect(
        () => DhParameter.validated(p: BigInt.from(21), g: BigInt.from(5)),
        throwsA(isA<ArgumentError>()),
      );
    });

    test(
      'agreement resolves omitted orders and enforces each named minimum',
      () {
        for (final group in DhGroup.values) {
          final named = group.parameter;
          final bare = DhParameter(p: named.p, g: named.g);
          expect(DhPkcs3Engine.fromParameter(bare).parameter, named);
          if (named.l != null) {
            expect(
              () => DhParameter.validated(
                p: named.p,
                g: named.g,
                l: named.l! - 1,
              ),
              throwsArgumentError,
            );
            final longer = DhPkcs3Engine.fromParameter(
              named.copyWith(l: named.l! + 1),
            );
            expect(
              longer.generateKeyPair().privateKey.value.bitLength,
              named.l! + 1,
            );
          }
        }
      },
    );

    test('an exact length near q is sampled within both limits', () {
      final domain = DhGroup.g24.parameter;
      final length = domain.q!.bitLength;
      final engine = DhPkcs3Engine.fromParameter(domain.copyWith(l: length));
      for (int i = 0; i < 8; i++) {
        final x = engine.generateKeyPair().privateKey.value;
        expect(x.bitLength, length);
        expect(x, lessThan(domain.q!));
      }
      final narrow = DhGroup.g23.parameter;
      expect(
        () => DhPkcs3Engine.fromParameter(
          narrow.copyWith(l: narrow.q!.bitLength),
        ),
        throwsArgumentError,
      );
    });

    test(
      'custom domains require bounded primes, a subgroup and a usable length',
      () {
        final known = DhGroup.g24.parameter;
        final g = known.g.modPow(BigInt.two, known.p);
        final q = known.q!;
        expect(
          () => DhPkcs3Engine.fromParameter(DhParameter(p: known.p, g: g)),
          throwsArgumentError,
        );
        expect(
          () => DhParameter.validated(p: known.p, g: g, q: q, l: 223),
          throwsArgumentError,
        );
        expect(
          () => DhParameter(p: (BigInt.one << 8192) + BigInt.one, g: g),
          throwsArgumentError,
        );
        expect(
          () => DhParameter.validated(p: known.p, g: g, q: BigInt.from(3)),
          throwsArgumentError,
        );
        expect(
          () => DhParameter.validated(
            p: known.p,
            g: known.g,
            q: (known.p - BigInt.one) >> 1,
          ),
          throwsArgumentError,
        );
        final compositeP = known.p * known.p;
        final liftedGenerator = g.modPow(known.p, compositeP);
        expect(liftedGenerator.modPow(q, compositeP), BigInt.one);
        expect(
          () => DhParameter.validated(p: compositeP, g: liftedGenerator, q: q),
          throwsArgumentError,
        );
        final compositeQ = q * BigInt.from(7);
        expect((known.p - BigInt.one) % compositeQ, BigInt.zero);
        expect(g.modPow(compositeQ, known.p), BigInt.one);
        expect(
          () => DhParameter.validated(p: known.p, g: g, q: compositeQ),
          throwsArgumentError,
        );
      },
    );

    test(
      'a validated custom subgroup accepts an omitted peer order and rejects nonmembers',
      () {
        final named = DhGroup.g24.parameter;
        final custom = DhParameter.validated(
          p: named.p,
          g: named.g.modPow(BigInt.two, named.p),
          q: named.q,
          l: 224,
        );
        final alice = DhPkcs3Engine.fromParameter(custom)..generateKeyPair();
        final bob = DhPkcs3Engine.fromParameter(custom)..generateKeyPair();
        final peer = DhPublicKey(
          bob.publicKey!.value,
          parameter: DhParameter(p: custom.p, g: custom.g),
        );
        expect(
          alice.computeSharedSecretBytes(peer),
          bob.computeSharedSecretBytes(alice.publicKey!),
        );
        expect(
          () => alice.computeSharedSecretBytes(
            DhPublicKey(custom.p - peer.value, parameter: peer.parameter),
          ),
          throwsArgumentError,
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    test('copyWith can clear nullable fields', () {
      DhParameter parameter = DhParameter(
        p: BigInt.from(23),
        g: BigInt.two,
        l: 4,
        q: BigInt.from(11),
      );

      DhParameter copy = parameter.copyWith(clearL: true, clearQ: true);

      expect(copy.l, isNull);
      expect(copy.q, isNull);
    });
  });

  group('Test fromPem', () {
    test('success', () {
      DhParameter parameter = DhParameter.fromPem(
        '-----BEGIN DH PARAMETERS-----'
        'MIGHAoGBAOZVzJ4E8766527Mp3FD71xEUYdmFan4tPcSuPO99H7n9xfAm7WytmRQgxNn2'
        'dz4X58FKLzVMY+x2rLyPOd8SLa3OB7tE+gKFMymswteN//lPbFeLWtyei787lGJNnjVDp'
        'qJFmo1nldMTDyl5Z+ueZJP5vGGs2ouvem/Cf5N5QRTAgEC'
        '-----END DH PARAMETERS-----',
      );

      expect(
        parameter.p,
        BigInt.parse(
          '16174684534979544089578127346063645214033836665911683110191438786'
          '88720767863273820410252501474817099496279161493180543004305959272'
          '8012986657471890730448667462206282342720723923088245217734370'
          '5925333516187409136597518853061525638160486071114568606481665'
          '999964483633719132036838469655517154312058275367764690003',
        ),
      );
      expect(parameter.p.bitLength, 1024);
      expect(parameter.g, BigInt.two);
      expect(parameter.l, isNull);
    });

    test('error', () {
      expect(
        () => DhParameter.fromPem(
          '-----BEGIN DH PARAMETERS-----'
          'MIGHAoGBAOZVzJ4E8766527Mp3FD71xEUYdmFan4tPcSuPO99H7n9xfAm7WytmRQgxNn2'
          'dz4X58FKLzVMY+x2rLyPOd8SLa3OB7tE+gKFMymswteN//lPbFeLWtyei787lGJNnjVDp'
          'qJFmo1nldMTDyl5Z+ueZJP5vGGs2ouvem/Cf5N5QRTdsfsdfAgEC'
          '-----END DH PARAMETERS-----',
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  test('Test toPem', () {
    DhParameter parameter = DhParameter(
      p: BigInt.parse(
        '16174684534979544089578127346063645214033836665911683110191438786'
        '88720767863273820410252501474817099496279161493180543004305959272'
        '8012986657471890730448667462206282342720723923088245217734370'
        '5925333516187409136597518853061525638160486071114568606481665'
        '999964483633719132036838469655517154312058275367764690003',
      ),
      g: BigInt.two,
      l: 256,
    );

    String pem = parameter.toPem();

    expect(pem, startsWith('-----BEGIN DH PARAMETERS-----\n'));
    expect(pem, endsWith('-----END DH PARAMETERS-----\n'));
    expect(DhParameter.fromPem(pem), parameter);
  });
}
