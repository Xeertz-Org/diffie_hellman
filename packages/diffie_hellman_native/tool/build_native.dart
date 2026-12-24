// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:diffie_hellman_native/src/third_party/openssl.record_use_mapping.g.dart';
import 'package:hooks/hooks.dart';

import '../hook/build.dart' as hook;
import '../hook/src/build_options.dart';
import '../hook/src/native_target.dart';
import '../hook/src/prebuilt.dart';
import '../hook/src/prebuilt.g.dart';
import '../hook/src/windows.dart';

/// Build a release candidate through the same validated hook as a consumer.
Future<void> main(List<String> args) async {
  if (args
      case ['--verify-remote'] ||
          ['--verify-remote', _] ||
          ['--verify-pub', _] ||
          ['--verify-local', _]) {
    final remote = args.first != '--verify-local';
    final forPub = args.first == '--verify-pub';
    if (forPub &&
        (defaultDistribution != Distribution.fetch ||
            publishedRelease != releaseTag)) {
      throw StateError('Enable verified downloads before publishing to Pub.');
    }
    if (remote && args.length == 2 && args.last != releaseTag) {
      throw StateError('Expected the pinned release $releaseTag.');
    }
    for (final target in NativeTarget.values) {
      await _verify(target, remote ? null : args.last, forPub: forPub);
    }
    return;
  }
  final targets = {for (final target in NativeTarget.values) target.id: target};
  if (args.length < 2 || args.length > 3 || !targets.containsKey(args.first)) {
    throw ArgumentError(
      'Usage: dart tool/build_native.dart <target> <directory> [archive]\n'
      '       dart tool/build_native.dart --verify-local <directory>\n'
      '       dart tool/build_native.dart --verify-remote [tag]\n'
      '       dart tool/build_native.dart --verify-pub <tag>\n'
      'Targets: ${targets.keys.join(', ')}',
    );
  }
  final target = targets[args.first]!;
  final directory = await Directory(args[1]).absolute.create(recursive: true);
  await testBuildHook(
    mainMethod: hook.main,
    linkingEnabled: true,
    extensions: [_extension(target)],
    userDefines: PackageUserDefines(
      workspacePubspec: PackageUserDefinesSource(
        basePath: Directory.current.uri,
        defines: {
          'build_mode': 'source',
          if (args.length == 3) 'openssl_archive': File(args[2]).absolute.path,
        },
      ),
    ),
    check: (input, output) async {
      final result = output.assets.code.single;
      if (result.linkMode is! DynamicLoadingBundled ||
          result.id != 'package:$libraryName/$assetName') {
        throw StateError('Expected the bundled $assetName library.');
      }
      await _checkExports(target, result.file!);
      final file = File.fromUri(directory.uri.resolve(target.filename));
      await File.fromUri(result.file!).copy(file.path);
      stdout.writeln(file.path);
    },
  );
}

Future<void> _verify(
  NativeTarget target,
  String? directory, {
  required bool forPub,
}) async {
  await testBuildHook(
    mainMethod: hook.main,
    extensions: [_extension(target, source: false)],
    userDefines: PackageUserDefines(
      workspacePubspec: PackageUserDefinesSource(
        basePath: Directory.current.uri,
        defines: {
          if (!forPub) 'build_mode': directory == null ? 'fetch' : 'local',
          if (!forPub && directory == null)
            'release_base_url': releaseDirectory.toString(),
          'local_path': ?directory,
        },
      ),
    ),
    check: (input, output) {
      final result = output.assets.code.single;
      if (result.linkMode is! DynamicLoadingBundled ||
          result.id != 'package:$libraryName/$assetName' ||
          result.file!.pathSegments.last !=
              target.os.dylibFileName(libraryName)) {
        throw StateError('Unexpected asset for ${target.id}.');
      }
      stdout.writeln('Verified ${target.filename}');
    },
  );
}

Future<void> _checkExports(NativeTarget target, Uri file) async {
  if (target.os == OS.windows) {
    final tools = await WindowsTools.resolve(target.arch);
    final result = await Process.run(
      tools.bin.resolve('dumpbin.exe').toFilePath(),
      ['/nologo', '/exports', '/dependents', file.toFilePath()],
      environment: tools.environment,
    );
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    final report = result.stdout as String;
    final dependencies = RegExp(
      r'^\s*(\S+\.dll)\s*$',
      multiLine: true,
      caseSensitive: false,
    ).allMatches(report).map((match) => match[1]!.toLowerCase()).toSet();
    const systemLibraries = {
      'kernel32.dll',
      'user32.dll',
      'advapi32.dll',
      'crypt32.dll',
      'bcrypt.dll',
      'ws2_32.dll',
      'gdi32.dll',
    };
    if (!dependencies.contains('kernel32.dll') ||
        !systemLibraries.containsAll(dependencies)) {
      throw StateError(
        'Unexpected dependencies for ${target.id}: $dependencies',
      );
    }
    final rows = RegExp(
      r'^\s*\d+\s+[0-9A-F]+\s+[0-9A-F]+\s+(\S+)',
      multiLine: true,
    );
    final exports = rows.allMatches(report).map((m) => m[1]!);
    _checkNames(target, exports, recordUseMapping.values);
    return;
  }
  final apple = target.os == OS.macOS || target.os == OS.iOS;
  final nm = target.os == OS.android
      ? _androidCompiler().compiler.resolve('llvm-nm').toFilePath()
      : 'nm';
  final result = await Process.run(nm, [
    if (apple) '-gUj' else ...['-D', '--defined-only', '-j'],
    file.toFilePath(),
  ]);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  final names = (result.stdout as String).trim().split(RegExp(r'\s+'));
  final expected = {
    for (final name in recordUseMapping.values) apple ? '_$name' : name,
  };
  _checkNames(target, names, expected);
}

void _checkNames(
  NativeTarget target,
  Iterable<String> names,
  Iterable<String> expected,
) {
  if (names.length != expected.length || !names.toSet().containsAll(expected)) {
    throw StateError('Unexpected symbols for ${target.id}: $names');
  }
}

CodeAssetExtension _extension(NativeTarget target, {bool source = true}) {
  final os = target.os;
  return CodeAssetExtension(
    targetOS: os,
    targetArchitecture: target.arch,
    linkModePreference: LinkModePreference.dynamic,
    macOS: os == OS.macOS
        ? MacOSCodeConfig(
            deploymentVersion: AppleVersion(NativeTarget.macosVersion),
          )
        : null,
    iOS: os == OS.iOS
        ? IOSCodeConfig(
            deploymentVersion: AppleVersion(target.iosVersion),
            targetSdk: target.sdk!,
          )
        : null,
    android: os == OS.android
        ? AndroidCodeConfig(targetNdkApi: NativeTarget.androidApi)
        : null,
    cCompiler: source && os == OS.android ? _androidCompiler() : null,
  );
}

CCompilerConfig _androidCompiler() {
  final ndk = Platform.environment['ANDROID_NDK_ROOT'];
  if (ndk == null || ndk.isEmpty) throw StateError('Set ANDROID_NDK_ROOT.');
  final host = Platform.isMacOS ? 'darwin' : 'linux';
  final bin = Directory(ndk).absolute.uri
      .resolve('toolchains/llvm/prebuilt/$host-x86_64/bin/');
  return CCompilerConfig(
    compiler: bin.resolve('clang'),
    archiver: bin.resolve('llvm-ar'),
    linker: bin.resolve('ld.lld'),
  );
}
