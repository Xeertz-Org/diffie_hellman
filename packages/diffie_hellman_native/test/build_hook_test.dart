import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:crypto/crypto.dart';
import 'package:diffie_hellman_native/src/hook/build_options.dart';
import 'package:diffie_hellman_native/src/hook/native_target.dart';
import 'package:diffie_hellman_native/src/hook/openssl_source.dart';
import 'package:diffie_hellman_native/src/hook/openssl_target.dart';
import 'package:diffie_hellman_native/src/hook/prebuilt.g.dart';
import 'package:diffie_hellman_native/src/hook/verified_file.dart';
import 'package:diffie_hellman_native/src/third_party/web_assets.g.dart';
import 'package:hooks/hooks.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../hook/build.dart' as hook;
import '../tool/prepare_release.dart' as release;
import '../tool/release_notes.dart';
import 'fixtures/native_host.dart';

void main() {
  test('the release pins cover the OpenSSL source and all targets', () async {
    final manifest =
        loadYaml(await File('pubspec.yaml').readAsString()) as YamlMap;
    expect(manifest['name'], libraryName);
    expect(
      releaseTag,
      matches(
        '^libcrypto-ecdh-${RegExp.escape(opensslVersion)}-r[1-9][0-9]*\$',
      ),
    );
    expect(prebuiltSourceDigest, opensslDigest);
    expect(prebuiltFiles.keys, unorderedEquals(NativeTarget.values));
    final digests = {for (final pin in prebuiltFiles.values) pin.digest};
    expect(digests, hasLength(NativeTarget.values.length));
    expect(digests, everyElement(matches(RegExp(r'^[a-f0-9]{64}$'))));
  });

  group('release preparation', () {
    test('links the binary release to its source, build and verification', () {
      final notes = releaseNotes('123');
      const repo = 'https://github.com/Xeertz-Org/diffie_hellman';
      expect(
        notes['name'],
        'libcrypto $opensslVersion · X25519, X448 & P-256 · ${releaseTag.split('-').last}',
      );
      final body = notes['body']!;
      final summary = body.split('\n\n').first;
      expect(summary, startsWith('Built `libcrypto`'));
      expect(summary, contains('Android, iOS, Linux, macOS and Windows'));
      expect(summary, contains('X25519, X448 and P-256'));
      expect(summary, contains('`$libraryName`'));
      expect(body, contains('WebAssembly'));
      expect(body, contains('README.md#browser-setup'));
      expect(body, isNot(contains('`dh.mjs`')));
      for (final name in webAssetHashes.keys) {
        expect(body, contains('`$name`'));
      }
      final text = body.replaceAll(']($repo/', '](');
      expect(text.toLowerCase(), isNot(contains('xeertz-org')));
      expect(body, contains('official **OpenSSL** $opensslVersion sources'));
      expect(summary, contains('exports only the functions'));
      expect(
        body,
        contains(
          'https://github.com/openssl/openssl/releases/tag/$opensslRelease',
        ),
      );
      expect(body, contains('($repo/actions/runs/123)'));
      expect(
        body,
        contains('($repo/releases/download/$releaseTag/SHA256SUMS)'),
      );
      expect(
        body,
        contains(
          '$repo/blob/$releaseTag/packages/$libraryName/README.md#use-local-binaries',
        ),
      );
      expect(
        body,
        contains('https://cli.github.com/manual/gh_release_verify-asset'),
      );
      expect(body, contains('not affiliated with or endorsed'));
      for (final invalid in ['', '0', '-1', '123\nother=456', '1/2']) {
        expect(() => releaseNotes(invalid), throwsArgumentError);
      }
    });

    test('uses platform-specific libcrypto names for all downloads', () {
      expect(
        {for (final t in NativeTarget.values) t: t.filename},
        {
          NativeTarget.androidArm: 'libcrypto-android-arm.so',
          NativeTarget.androidArm64: 'libcrypto-android-arm64.so',
          NativeTarget.androidX64: 'libcrypto-android-x64.so',
          NativeTarget.iosArm64: 'libcrypto-ios-arm64.dylib',
          NativeTarget.iosSimulatorArm64: 'libcrypto-ios-simulator-arm64.dylib',
          NativeTarget.iosSimulatorX64: 'libcrypto-ios-simulator-x64.dylib',
          NativeTarget.linuxArm64: 'libcrypto-linux-arm64.so',
          NativeTarget.linuxX64: 'libcrypto-linux-x64.so',
          NativeTarget.macosArm64: 'libcrypto-macos-arm64.dylib',
          NativeTarget.macosX64: 'libcrypto-macos-x64.dylib',
          NativeTarget.windowsArm64: 'libcrypto-windows-arm64.dll',
          NativeTarget.windowsX64: 'libcrypto-windows-x64.dll',
        },
      );
    });

    Future<Directory> outputs() async {
      final dir = await _temporary();
      for (final target in NativeTarget.values) {
        await File.fromUri(dir.uri.resolve(target.filename))
            .writeAsString(target.id);
      }
      return dir;
    }

    test(
      'rejects foreign files and links before writing release metadata',
      () async {
        final dir = await outputs();
        Future<void> expectNoWrites() async {
          Future<List<String>> entries() =>
              dir.list(followLinks: false).map((file) => file.path).toList();
          final before = await entries();
          await expectLater(release.main([dir.path]), throwsStateError);
          expect(await entries(), unorderedEquals(before));
        }

        final extra = File.fromUri(dir.uri.resolve('other.so'));
        await extra.writeAsString('not a target');
        await expectNoWrites();
        await extra.delete();
        final outside = File.fromUri(
          (await _temporary()).uri.resolve('outside'),
        );
        await outside.writeAsString('unchanged');
        final link = Link.fromUri(dir.uri.resolve('SHA256SUMS'));
        await link.create(outside.path);
        await expectNoWrites();
        expect(await link.target(), outside.path);
        expect(await outside.readAsString(), 'unchanged');
      },
    );

    test('a self-consistent candidate cannot approve its own pins', () async {
      final dir = await outputs();
      await release.main([dir.path]);
      final sums = File.fromUri(dir.uri.resolve('SHA256SUMS'));
      final original = await sums.readAsString();
      await expectLater(
        release.main(['--check', dir.path]),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'reason',
            contains('lib/src/hook/prebuilt.g.dart'),
          ),
        ),
      );
      expect(await sums.readAsString(), original);
    });

    test('ships only the verified ECDH files and their notices', () async {
      final dir = await outputs();
      await release.main([dir.path]);
      final sums = await File.fromUri(dir.uri.resolve('SHA256SUMS'))
          .readAsLines();
      final notice = await File('third_party/web/NOTICE.txt').readAsBytes();
      final expected = {
        ...webAssetHashes,
        'NOTICE-ecdh.txt': sha256.convert(notice).toString(),
      };
      final files = {
        for (final t in NativeTarget.values) t.filename,
        ...expected.keys,
        'LICENSE.txt',
        'LICENSE-OpenSSL.txt',
      };
      expect(sums.map((line) => line.split('  ').last), unorderedEquals(files));
      expect(
        await dir.list().map((entry) => entry.uri.pathSegments.last).toList(),
        unorderedEquals([...files, 'SHA256SUMS', 'prebuilt.g.dart.txt']),
      );
      for (final MapEntry(key: name, value: hash) in expected.entries) {
        final file = File.fromUri(dir.uri.resolve(name));
        final bytes = await file.readAsBytes();
        expect(sha256.convert(bytes).toString(), hash, reason: name);
        expect(sums, contains('$hash  $name'));
        bytes[0] ^= 1;
        await file.writeAsBytes(bytes);
        await expectLater(
          release.main(['--check', dir.path]),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'reason',
              contains(name),
            ),
          ),
        );
        bytes[0] ^= 1;
        await file.writeAsBytes(bytes);
      }
    });
  });

  test(
    'verified cache hits stay offline and reject same-size corruption',
    () async {
      const pin = VerifiedFile(
        3,
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      final dir = await _temporary();
      final cache = File.fromUri(dir.uri.resolve('cached'));
      final local = File.fromUri(dir.uri.resolve('local'));
      Future<File> resolve([Uri? source]) => pin.resolve(
        cache,
        url: Uri.parse('https://example.invalid/binary'),
        hint: '',
        local: source,
      );
      await local.writeAsString('abc');
      await resolve(local.uri);
      await local.writeAsString('abd');
      await expectLater(resolve(local.uri), throwsStateError);
      expect(await (await resolve()).readAsString(), 'abc');
      await cache.writeAsString('ABC');
      await expectLater(resolve(), throwsStateError);
      expect(await dir.list().length, 2);
    },
  );

  test('a corrupt local release cannot replace the cached source', () async {
    final cache = await _temporary();
    final archive = File.fromUri(cache.uri.resolve(opensslArchive));
    await archive.writeAsString('previous cache');
    final invalid = File.fromUri(cache.uri.resolve('local.tar.gz'));
    await invalid.writeAsBytes([1, 2, 3]);

    for (final size in [3, opensslArchiveSize]) {
      // The second file has exactly the right length but the wrong digest.
      final file = await invalid.open(mode: FileMode.append);
      await file.truncate(size);
      await file.close();
      await expectLater(
        opensslSource(cache, localArchive: invalid.uri),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('SHA-256'),
          ),
        ),
      );
      expect(await archive.readAsString(), 'previous cache');
      expect(await cache.list().length, 2);
    }
  });

  test('selects separate device and simulator builds with full deployment versions', () {
    for (final (sdk, arch, target, flag) in [
      (
        IOSSdk.iPhoneOS,
        Architecture.arm64,
        'ios64-xcrun',
        '-miphoneos-version-min=15.2.1',
      ),
      (
        IOSSdk.iPhoneSimulator,
        Architecture.arm64,
        'iossimulator-arm64-xcrun',
        '-mios-simulator-version-min=15.2.1',
      ),
      (
        IOSSdk.iPhoneSimulator,
        Architecture.x64,
        'iossimulator-x86_64-xcrun',
        '-mios-simulator-version-min=15.2.1',
      ),
    ]) {
      final result = _target(
        CodeAssetExtension(
          targetArchitecture: arch,
          targetOS: OS.iOS,
          linkModePreference: LinkModePreference.dynamic,
          iOS: IOSCodeConfig(
            targetSdk: sdk,
            deploymentVersion: AppleVersion(15, minor: 2, patch: 1),
          ),
        ),
      );
      expect(result.options, containsAll([target, flag]));
    }
  });

  test(
    'uses the Android compiler and minimum API selected by Flutter',
    () async {
      final ndk = await _temporary();
      final bin = ndk.uri.resolve('toolchains/llvm/prebuilt/host/bin/');
      final toolchain = CCompilerConfig(
        archiver: bin.resolve('llvm-ar'),
        compiler: bin.resolve('clang'),
        linker: bin.resolve('ld.lld'),
      );
      OpenSslTarget target(CCompilerConfig? tools) => _target(
        CodeAssetExtension(
          targetArchitecture: Architecture.arm64,
          targetOS: OS.android,
          linkModePreference: LinkModePreference.dynamic,
          android: AndroidCodeConfig(targetNdkApi: 26),
          cCompiler: tools,
        ),
      );

      expect(() => target(null), throwsStateError);
      expect(() => target(toolchain), throwsStateError);
      await File.fromUri(ndk.uri.resolve('source.properties')).create();
      final result = target(toolchain);
      expect(
        result.options,
        containsAll(['android-arm64', '-D__ANDROID_API__=26']),
      );
      expect(result.environment['PATH'], startsWith('${bin.toFilePath()}:'));
      expect(Directory(result.environment['ANDROID_NDK_ROOT']!).uri, ndk.uri);
    },
  );

  test('selects the macOS SDK even when no SDKROOT is inherited', () {
    for (final (arch, name) in [
      (Architecture.arm64, 'darwin64-arm64'),
      (Architecture.x64, 'darwin64-x86_64'),
    ]) {
      final result = _target(
        CodeAssetExtension(
          targetArchitecture: arch,
          targetOS: OS.macOS,
          linkModePreference: LinkModePreference.dynamic,
          macOS: MacOSCodeConfig(deploymentVersion: AppleVersion(13, minor: 2)),
        ),
      );
      expect(result.environment['CC'], 'xcrun --sdk macosx cc');
      expect(
        result.options,
        containsAll([name, '-mmacosx-version-min=13.2.0']),
      );
    }
  });

  if (Platform.isLinux && nativeHostSupported) {
    test('uses Clang by default on Linux and honors the selected compiler', () {
      final bin = Directory.systemTemp.uri;
      final compiler = CCompilerConfig(
        archiver: bin.resolve('ar'),
        compiler: bin.resolve('toolchain/clang'),
        linker: bin.resolve('ld'),
      );
      for (final tools in [null, compiler]) {
        final result = _target(
          CodeAssetExtension(
            targetArchitecture: Architecture.current,
            targetOS: OS.linux,
            linkModePreference: LinkModePreference.dynamic,
            cCompiler: tools,
          ),
        );
        expect(
          result.environment['CC'],
          tools?.compiler.toFilePath() ?? 'clang',
        );
      }
    });
  }

  test('skips unsupported targets before opening the source archive', () async {
    for (final extensions in <List<CodeAssetExtension>>[
      const [],
      for (final (os, arch) in [
        (OS.windows, Architecture.ia32),
        (OS.linux, Architecture.arm),
        (OS.linux, Architecture.riscv64),
      ])
        [
          CodeAssetExtension(
            targetArchitecture: arch,
            targetOS: os,
            linkModePreference: LinkModePreference.dynamic,
          ),
        ],
    ]) {
      await _buildWithMissingArchive(extensions);
    }
  });

  final mac = CodeAssetExtension(
    targetArchitecture: Architecture.arm64,
    targetOS: OS.macOS,
    linkModePreference: LinkModePreference.dynamic,
    macOS: MacOSCodeConfig(deploymentVersion: AppleVersion(13)),
  );

  for (final arch in [Architecture.x64, Architecture.arm64]) {
    final windows = CodeAssetExtension(
      targetArchitecture: arch,
      targetOS: OS.windows,
      linkModePreference: LinkModePreference.dynamic,
    );
    test('selects and verifies the Windows ${arch.name} DLL', () async {
      final code = _input(windows).config.code;
      final target = NativeTarget.forConfig(code);
      expect(target?.filename, 'libcrypto-windows-${arch.name}.dll');
      expect(target?.acceptsPrebuilt(code), isTrue);
      await _buildWithMissingArchive([windows], enabled: false);
      final directory = await _temporary();
      final dll = File.fromUri(directory.uri.resolve(target!.filename));
      await dll.writeAsBytes([1, 2, 3]);
      await expectLater(
        _build(
          [windows],
          {'build_mode': 'local', 'local_path': directory.path},
        ),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('SHA-256'),
          ),
        ),
      );
    });
  }

  test('defaults to downloads only for compatible builds', () {
    final defines = _input(mac).userDefines;
    expect(
      BuildOptions.parse(defines, acceptsPrebuilt: true).mode,
      Distribution.fetch,
    );
    expect(
      BuildOptions.parse(defines, acceptsPrebuilt: false).mode,
      Distribution.source,
    );
  });

  test('an HTTPS mirror selects verified downloads on compatible builds', () {
    const url = 'https://example.org/libcrypto';
    final input = _input(mac, defines: {'release_base_url': url});
    final options = BuildOptions.parse(
      input.userDefines,
      acceptsPrebuilt: true,
    );
    expect(options.mode, Distribution.fetch);
    expect(options.mirror, Uri.parse('$url/'));
    expect(
      () => BuildOptions.parse(input.userDefines, acceptsPrebuilt: false),
      throwsArgumentError,
    );
  });

  test('native builds use the archive by default and when enabled', () async {
    for (final enabled in [null, true]) {
      await expectLater(
        _buildWithMissingArchive([mac], enabled: enabled),
        throwsA(isA<FileSystemException>()),
      );
    }
  });

  test(
    'enabled: false skips the archive and Android toolchain lookup',
    () async {
      final android = CodeAssetExtension(
        targetArchitecture: Architecture.arm64,
        targetOS: OS.android,
        linkModePreference: LinkModePreference.dynamic,
        android: AndroidCodeConfig(targetNdkApi: 26),
      );
      for (final target in [mac, android]) {
        await _buildWithMissingArchive([target], enabled: false);
      }
    },
  );

  test(
    'disabled and unsupported targets skip all distribution settings',
    () async {
      const invalid = {'build_mode': 'unknown', 'local_path': 1};
      await _build([mac], {...invalid, 'enabled': false});
      await _build([
        CodeAssetExtension(
          targetOS: OS.windows,
          targetArchitecture: Architecture.ia32,
          linkModePreference: LinkModePreference.dynamic,
        ),
      ], invalid);
    },
  );

  test('rejects unknown modes and conflicting inputs before any I/O', () async {
    for (final (option, defines) in <(String, Map<String, Object>)>[
      ('build_mode', {'build_mode': 'auto', 'openssl_archive': 'missing'}),
      ('build_mode', {'build_mode': false}),
      ('local_path', {'build_mode': 'local'}),
      ('local_path', {'build_mode': 'local', 'local_path': 4}),
      ('local_path', {'build_mode': 'local', 'local_path': '  '}),
      ('local_path', {'build_mode': 'source', 'local_path': 'missing'}),
      ('local_path', {'build_mode': 'fetch', 'local_path': 'missing'}),
      (
        'openssl_archive',
        {'build_mode': 'fetch', 'openssl_archive': 'missing'},
      ),
      (
        'openssl_archive',
        {'build_mode': 'local', 'local_path': 'x', 'openssl_archive': 'y'},
      ),
      ('openssl_archive', {'openssl_archive': true}),
      (
        'release_base_url',
        {'build_mode': 'source', 'release_base_url': 'https://example.org/'},
      ),
      for (final url in [
        false,
        'http://example.org',
        'https://',
        'https://example.org/?x=1',
        'https://example.org/#path',
      ])
        ('release_base_url', {'build_mode': 'fetch', 'release_base_url': url}),
    ]) {
      await expectLater(
        _build([mac], defines),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains(option),
          ),
        ),
        reason: '$defines',
      );
    }
  });

  test(
    'local mode checks the input even without an Android compiler',
    () async {
      final android = CodeAssetExtension(
        targetArchitecture: Architecture.arm64,
        targetOS: OS.android,
        linkModePreference: LinkModePreference.dynamic,
        android: AndroidCodeConfig(targetNdkApi: 26),
      );
      final directory = await _temporary();
      final library = File.fromUri(
        directory.uri.resolve('libcrypto-android-arm64.so'),
      );
      await library.writeAsBytes([1, 2, 3]);
      for (final path in [directory.path, library.path]) {
        await expectLater(
          _build([android], {'build_mode': 'local', 'local_path': path}),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'message',
              contains('SHA-256'),
            ),
          ),
        );
      }
    },
  );

  test(
    'an incompatible prebuilt target fails before accessing files',
    () async {
      for (final target in [
        CodeAssetExtension(
          targetArchitecture: Architecture.arm64,
          targetOS: OS.android,
          linkModePreference: LinkModePreference.dynamic,
          android: AndroidCodeConfig(targetNdkApi: 20),
        ),
        CodeAssetExtension(
          targetArchitecture: Architecture.x64,
          targetOS: OS.macOS,
          linkModePreference: LinkModePreference.dynamic,
          macOS: MacOSCodeConfig(
            deploymentVersion: AppleVersion(10, minor: 15),
          ),
        ),
        for (final (sdk, version) in [
          (IOSSdk.iPhoneOS, 11),
          (IOSSdk.iPhoneSimulator, 13),
        ])
          CodeAssetExtension(
            targetArchitecture: Architecture.arm64,
            targetOS: OS.iOS,
            linkModePreference: LinkModePreference.dynamic,
            iOS: IOSCodeConfig(
              targetSdk: sdk,
              deploymentVersion: AppleVersion(version),
            ),
          ),
      ]) {
        await expectLater(
          _build([target], {'build_mode': 'local', 'local_path': 'missing'}),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.message,
              'message',
              contains('compatible prebuilt'),
            ),
          ),
        );
      }
    },
  );

  test('enabled requires a boolean before accessing the archive', () async {
    for (final value in ['false', 0, <String>[]]) {
      await expectLater(
        _buildWithMissingArchive([mac], enabled: value),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            contains('hooks.user_defines.diffie_hellman_native.enabled'),
          ),
        ),
        reason: 'enabled: $value',
      );
    }
  });

  test(
    'old features settings give migration guidance even if disabled',
    () async {
      for (final settings in [
        {'features': 'ecdh'},
        {'features': <String>[]},
        {
          'features': ['ecdh'],
        },
        {'features': <String>[], 'enabled': false},
      ]) {
        await expectLater(
          _build([mac], {...settings, 'openssl_archive': 'missing.tar.gz'}),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.message,
              'message',
              allOf(
                contains('Replace features: [] with enabled: false'),
                contains('remove features: [ecdh]'),
              ),
            ),
          ),
          reason: '$settings',
        );
      }
    },
  );
}

Future<void> _buildWithMissingArchive(
  List<CodeAssetExtension> extensions, {
  Object? enabled,
}) => _build(extensions, {
  'enabled': ?enabled,
  'openssl_archive': 'missing.tar.gz',
});

PackageUserDefines _userDefines(Directory root, Map<String, Object?> defines) =>
    PackageUserDefines(
      workspacePubspec: PackageUserDefinesSource(
        defines: defines,
        basePath: root.uri,
      ),
    );

Future<void> _build(
  List<CodeAssetExtension> extensions,
  Map<String, Object?> defines,
) async {
  final temporary = await _temporary();
  await testBuildHook(
    mainMethod: hook.main,
    extensions: extensions,
    userDefines: _userDefines(temporary, defines),
    check: (_, output) {
      expect(output.dependencies, isEmpty);
      expect(output.assets.encodedAssets, isEmpty);
    },
  );
}

Future<Directory> _temporary() async {
  final dir = await Directory.systemTemp.createTemp('ecdh_hook_');
  addTearDown(() => dir.delete(recursive: true));
  return dir;
}

BuildInput _input(
  CodeAssetExtension extension, {
  Map<String, Object?>? defines,
}) {
  final temporary = Directory.systemTemp.createTempSync('ecdh_target_');
  addTearDown(() => temporary.delete(recursive: true));
  final input = BuildInputBuilder()
    ..setupShared(
      packageRoot: Directory.current.uri,
      packageName: 'diffie_hellman_native',
      outputDirectoryShared: temporary.uri,
      outputFile: temporary.uri.resolve('output.json'),
      userDefines: defines == null ? null : _userDefines(temporary, defines),
    )
    ..setupBuildInput()
    ..config.setupBuild(linkingEnabled: false)
    ..addExtension(extension);
  return input.build();
}

OpenSslTarget _target(CodeAssetExtension extension) {
  final code = _input(extension).config.code;
  return OpenSslTarget.forConfig(code, NativeTarget.forConfig(code)!);
}
