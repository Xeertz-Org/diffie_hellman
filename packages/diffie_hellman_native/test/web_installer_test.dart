@TestOn('vm')
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman_native/src/third_party/web_assets.g.dart';
import 'package:test/test.dart';

void main() {
  test('the installer copies the pinned pair and preserves changes', () async {
    final parent = await Directory.systemTemp.createTemp('ecdh-assets-');
    addTearDown(() => parent.delete(recursive: true));
    final target = Directory.fromUri(parent.uri.resolve('web files/'));

    Future<int> install() async {
      final result = await Process.run(Platform.resolvedExecutable, [
        '--packages=.dart_tool/package_config.json',
        'package:diffie_hellman_native/install_web.dart',
        target.path,
      ]);
      return result.exitCode;
    }

    expect(await install(), 0);
    expect(await install(), 0);
    for (final entry in webAssetHashes.entries) {
      final file = File.fromUri(target.uri.resolve(entry.key));
      final digest = await sha256.bind(file.openRead()).first;
      expect(digest.toString(), entry.value);
    }

    final changed = File.fromUri(target.uri.resolve('runtime.mjs'));
    await changed.writeAsString('application file');
    expect(await install(), 1);
    expect(await changed.readAsString(), 'application file');
  });
}
