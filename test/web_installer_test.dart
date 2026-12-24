@TestOn('vm')
library;

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:diffie_hellman/src/third_party/dh_worker.g.dart';
import 'package:test/test.dart';

void main() {
  test('installs only the pinned worker without overwriting files', () async {
    final parent = await Directory.systemTemp.createTemp('dh-assets-');
    addTearDown(() => parent.delete(recursive: true));
    final target = Directory.fromUri(parent.uri.resolve('web files/'));
    Future<int> install() async {
      final result = await Process.run(Platform.resolvedExecutable, [
        '--packages=.dart_tool/package_config.json',
        'package:diffie_hellman/install_web.dart',
        target.path,
      ]);
      return result.exitCode;
    }

    expect(await install(), 0);
    expect(await install(), 0);
    final file = File.fromUri(target.uri.resolve('dh.mjs'));
    expect((await target.list().single).path, file.path);
    expect((await sha256.bind(file.openRead()).first).toString(), dhWorkerHash);
    await file.writeAsString('application file');
    expect(await install(), 1);
    expect(await file.readAsString(), 'application file');
  });
}
