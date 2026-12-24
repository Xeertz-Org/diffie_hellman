import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:diffie_hellman_native/src/third_party/openssl.record_use_mapping.g.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

import 'src/build_crypto.dart';
import 'src/build_options.dart';
import 'src/native_target.dart';
import 'src/openssl_target.dart';
import 'src/prebuilt.dart';

Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  final features = _features(input.userDefines['features']);
  if (!features.contains(_Feature.ecdh)) return;

  final code = input.config.code;
  final platform = NativeTarget.forConfig(code);
  if (platform == null) return;
  final options = BuildOptions.parse(
    input.userDefines,
    acceptsPrebuilt: platform.acceptsPrebuilt(code),
  );
  if (options.mode != Distribution.source) {
    return bundlePrebuilt(input, output, platform, options);
  }

  final target = OpenSslTarget.forConfig(code, platform);
  final local = options.path;
  if (local != null) output.dependencies.add(local);
  final cache = Directory.fromUri(input.outputDirectoryShared);
  final library = await buildCrypto(target, cache, localArchive: local);
  final directory = Directory.fromUri(input.outputDirectory);
  if (code.targetOS == OS.windows) {
    final dll = await _linkWindows(directory, library, platform.arch);
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: assetName,
        linkMode: DynamicLoadingBundled(),
        file: dll,
      ),
    );
    return;
  }
  final apple = code.targetOS == OS.macOS || code.targetOS == OS.iOS;
  final flags = await _linkerFlags(directory, apple: apple);
  await CBuilder.library(
    name: input.packageName,
    assetName: assetName,
    sources: [library.path],
    flags: flags,
    frameworks: const [],
    libraries: [if (!apple) 'dl', if (code.targetOS == OS.linux) 'pthread'],
    trackDependencies: false,
  ).run(input: input, output: output);
});

enum _Feature { ecdh }

Set<_Feature> _features(Object? value) {
  // Adding a family must not enable it for existing applications.
  if (value == null) return const {_Feature.ecdh};
  const option = 'hooks.user_defines.diffie_hellman_native.features';
  if (value is! List<Object?>) {
    throw ArgumentError('$option must be a list of feature names.');
  }
  final supported = _Feature.values.asNameMap();
  final selected = <_Feature>{};
  for (final (index, name) in value.indexed) {
    final feature = supported[name];
    if (feature == null) {
      throw ArgumentError(
        '$option[$index] must be one of ${supported.keys.join(', ')}.',
      );
    }
    selected.add(feature);
  }
  return selected;
}

// Keep the copy of libcrypto private to this library, including on hosts
// that load a different OpenSSL version into the same process.
Future<List<String>> _linkerFlags(
  Directory directory, {
  required bool apple,
}) async {
  final symbols = recordUseMapping.values;
  final file = File.fromUri(directory.uri.resolve('exports.txt'));
  if (apple) {
    await file.writeAsString(symbols.map((name) => '_$name\n').join());
    return [
      for (final entry in recordUseMapping.entries) ...[
        '-Wl,-u,_${entry.key}',
        '-Wl,-alias,_${entry.key},_${entry.value}',
      ],
      '-Xlinker',
      '-exported_symbols_list',
      '-Xlinker',
      file.path,
      '-Wl,-dead_strip,-x',
      '-Wl,-install_name,@rpath/${OS.macOS.dylibFileName(libraryName)}',
    ];
  }
  await file.writeAsString('{ global: ${symbols.join('; ')}; local: *; };\n');
  return [
    for (final entry in recordUseMapping.entries) ...[
      '-Wl,-u,${entry.key}',
      '-Wl,--defsym=${entry.value}=${entry.key}',
    ],
    '-Xlinker',
    '--version-script=${file.path}',
    '-Wl,--gc-sections,-Bsymbolic,-z,defs,-z,relro,-z,now,-z,noexecstack,-s',
  ];
}

// Export the same aliases as the Unix linkers without exposing libcrypto's API.
Future<Uri> _linkWindows(
  Directory directory,
  File library,
  Architecture arch,
) async {
  final dll = directory.uri.resolve(OS.windows.dylibFileName(libraryName));
  final result = await Process.run('link.exe', [
    '/NOLOGO',
    '/DLL',
    '/MACHINE:${arch.name}',
    '/OUT:${dll.toFilePath()}',
    '/NOIMPLIB',
    '/OPT:REF,ICF',
    '/Brepro',
    for (final entry in recordUseMapping.entries)
      '/EXPORT:${entry.value}=${entry.key}',
    library.path,
    'libcmt.lib',
    'kernel32.lib',
    'advapi32.lib',
    'crypt32.lib',
    'ws2_32.lib',
    'gdi32.lib',
    'user32.lib',
    'bcrypt.lib',
  ], workingDirectory: directory.path);
  if (result.exitCode != 0) {
    throw StateError(
      'Failed to link ${library.path}: ${result.stdout}\n${result.stderr}',
    );
  }
  return dll;
}
