import 'dart:collection';
import 'dart:typed_data';

import 'package:diffie_hellman/diffie_hellman.dart';
import 'package:test/test.dart';

const _web = bool.fromEnvironment('dart.library.js_interop');
final _assets = _web
    ? DhWebAssets.fromBase(Uri.base.resolve('packages/diffie_hellman/assets/'))
    : null;

Future<K> directions<P extends Object, K extends DirectionalKeys>(
  KeyAgreementSession<P, K> session,
  P peer,
) => session.deriveDirectionalKeys(
  peer,
  salt: [1],
  sendInfo: [2],
  receiveInfo: [3],
);

void main() {
  const group = DhGroup.ffdhe2048;
  final engine = DhPkcs3Engine.fromGroup(group);
  final pair = engine.generateKeyPair();

  Future<DhSession> open() async {
    final session = await DhSession.generate(group, webAssets: _assets);
    addTearDown(session.dispose);
    return session;
  }

  test('matches the synchronous engine in both directions', () async {
    expect(await DhSession.supports(group, webAssets: _assets), isTrue);
    final local = await open();
    final remote = engine.deriveDirectionalKeys(
      local.publicKey,
      salt: [1],
      sendInfo: [3],
      receiveInfo: [2],
    );
    final DhDirectionalKeys keys = await directions(local, pair.publicKey);
    expect(keys.send, remote.receive);
    expect(keys.receive, remote.send);
    expect(
      await local.deriveKey(pair.publicKey, salt: [1], info: [2]),
      keys.send,
    );
    expect(local.parameter, group.parameter);
    expect(local.publicKey.parameter, group.parameter);
  });

  test(
    'checks imported pairs and preserves private length and omitted order',
    () async {
      final imported = await DhSession.fromKeyPair(pair, webAssets: _assets);
      addTearDown(imported.dispose);
      expect(imported.publicKey, pair.publicKey);
      final bare = DhParameter(p: group.parameter.p, g: group.parameter.g);
      final other = await DhSession.fromParameter(bare, webAssets: _assets);
      addTearDown(other.dispose);
      expect(other.parameter, group.parameter);
      expect(
        await imported.deriveKey(other.publicKey, salt: []),
        engine.deriveKey(other.publicKey, salt: []),
      );
      final mismatch = DhKeyPair(
        privateKey: pair.privateKey,
        publicKey: DhPublicKey(BigInt.one, parameter: bare),
      );
      await expectLater(
        DhSession.fromKeyPair(mismatch, webAssets: _assets),
        throwsArgumentError,
      );
      expect(
        await other.deriveKey(imported.publicKey, salt: []),
        engine.deriveKey(other.publicKey, salt: []),
      );
    },
  );

  test('preserves imported length checks for legacy keys', () async {
    final group = DhGroup.g23.parameter;
    final legacy = group.copyWith(l: group.q!.bitLength);
    DhKeyPair imported(BigInt x) => DhKeyPair(
      privateKey: DhPrivateKey(x, parameter: legacy),
      publicKey: DhPublicKey(group.g.modPow(x, group.p), parameter: group),
    );
    final pair = imported(group.q! - BigInt.two);
    final session = await DhSession.fromKeyPair(pair, webAssets: _assets);
    addTearDown(session.dispose);
    expect(session.parameter, DhPkcs3Engine.fromKeyPair(pair).parameter);
    await expectLater(
      DhSession.fromKeyPair(imported(BigInt.two), webAssets: _assets),
      throwsArgumentError,
    );
    await expectLater(
      DhSession.fromKeyPair(
        DhKeyPair(
          privateKey: pair.privateKey,
          publicKey: imported(BigInt.two).publicKey,
        ),
        webAssets: _assets,
      ),
      throwsArgumentError,
    );
  });

  test('uses the public half’s order for an imported custom group', () async {
    final group = DhGroup.g24.parameter;
    final p = group.p;
    final g = group.g.modPow(BigInt.two, p);
    final bare = DhParameter(p: p, g: g);
    final full = bare.copyWith(q: group.q);
    final pair = DhKeyPair(
      privateKey: DhPrivateKey(BigInt.two, parameter: bare),
      publicKey: DhPublicKey(g.modPow(BigInt.two, p), parameter: full),
    );
    final session = await DhSession.fromKeyPair(pair, webAssets: _assets);
    addTearDown(session.dispose);
    expect(session.parameter, full);
    final other = DhPkcs3Engine.fromParameter(full)..generateKeyPair();
    expect(
      await session.deriveKey(
        DhPublicKey(other.publicKey!.value, parameter: bare),
        salt: [1],
      ),
      other.deriveKey(pair.publicKey, salt: [1]),
    );
    await expectLater(
      DhSession.fromParameter(bare, webAssets: _assets),
      throwsArgumentError,
    );
  }, timeout: const Timeout(Duration(minutes: 5)));

  test('resolves explicit and hashed web assets', () {
    final base = Uri.parse('https://example.test/a/');
    expect(DhWebAssets.fromBase(base).worker, base.resolve('dh.mjs'));
    expect(() => DhWebAssets.fromBase(base.resolve('b')), throwsArgumentError);
    final files = DhWebAssets.flutter((path) {
      expect(path, 'packages/diffie_hellman/assets/dh.mjs');
      return 'assets/dh-abcd.mjs';
    }, base: base);
    expect(files.worker, base.resolve('assets/dh-abcd.mjs'));
  });

  test('rejects invalid groups, peer values, lengths and labels', () async {
    await expectLater(
      DhSession.fromParameter(
        DhParameter(p: BigInt.from(23), g: BigInt.two),
        webAssets: _assets,
      ),
      throwsArgumentError,
    );
    final local = await open();
    for (final peer in [
      DhPublicKey(BigInt.one, parameter: group.parameter),
      DhPublicKey(group.parameter.p - BigInt.one, parameter: group.parameter),
      DhPublicKey(pair.publicKey.value, parameter: DhGroup.ffdhe3072.parameter),
    ]) {
      await expectLater(local.deriveKey(peer, salt: []), throwsArgumentError);
    }
    for (final n in [0, 8161]) {
      await expectLater(
        local.deriveKey(pair.publicKey, salt: [], length: n),
        throwsArgumentError,
      );
    }
    for (final (send, receive) in <(List<int>, List<int>)>[
      ([], [1]),
      ([2], []),
      ([3], [3]),
      ([-1], [4]),
      ([0], [256]),
    ]) {
      await expectLater(
        local.deriveDirectionalKeys(
          pair.publicKey,
          salt: [],
          sendInfo: send,
          receiveInfo: receive,
        ),
        throwsArgumentError,
      );
    }
    await expectLater(
      local.deriveKey(pair.publicKey, salt: [256]),
      throwsArgumentError,
    );
    final info = Uint8List(1100);
    expect(
      await local.deriveKey(pair.publicKey, salt: [], info: info, length: 8160),
      engine.deriveKey(local.publicKey, salt: [], info: info, length: 8160),
    );
  });

  test('concurrent sessions take snapshots and close independently', () async {
    final [a, b] = await Future.wait([open(), open()]);
    expect(a.publicKey, isNot(b.publicKey));
    final salt = [9], info = [4];
    final pending = a.deriveKey(b.publicKey, salt: salt, info: info, length: 1);
    salt.clear();
    info.clear();
    final closing = a.dispose();
    expect(a.isDisposed, isTrue);
    await expectLater(a.deriveKey(b.publicKey, salt: []), throwsStateError);
    await Future.wait([closing, a.dispose()]);
    expect(
      await pending,
      await b.deriveKey(a.publicKey, salt: [9], info: [4], length: 1),
    );
    expect(b.isDisposed, isFalse);
  });

  test('rechecks disposal after reading caller lists', () async {
    final local = await open();
    final salt = UnmodifiableListView(
      Iterable.generate(1, (_) {
        local.dispose();
        return 1;
      }),
    );
    await expectLater(
      local.deriveKey(pair.publicKey, salt: salt),
      throwsStateError,
    );
  });

  if (_web) {
    test('requires explicit assets and rejects a different origin', () async {
      expect(await DhSession.supports(group), isFalse);
      await expectLater(DhSession.generate(group), throwsUnsupportedError);
      await expectLater(
        DhSession.generate(
          group,
          webAssets: DhWebAssets(
            worker: _assets!.worker.replace(host: 'example.invalid'),
          ),
        ),
        throwsArgumentError,
      );
    });
  }
}
