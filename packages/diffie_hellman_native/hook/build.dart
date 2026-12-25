import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:diffie_hellman_native/src/hook/build_crypto.dart';
import 'package:diffie_hellman_native/src/hook/build_options.dart';
import 'package:diffie_hellman_native/src/hook/native_target.dart';
import 'package:diffie_hellman_native/src/hook/openssl_target.dart';
import 'package:diffie_hellman_native/src/hook/prebuilt.dart';
import 'package:diffie_hellman_native/src/hook/windows.dart';
import 'package:diffie_hellman_native/src/third_party/openssl.record_use_mapping.g.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

Future<void> main(List<String> args) => build(args, (input, output) async {
  if (!input.config.buildCodeAssets) return;
  if (!BuildOptions.isEnabled(input.userDefines)) return;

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

  final windows = platform.os == OS.windows
      ? await WindowsTools.resolve(platform.arch, code.cCompiler)
      : null;
  final target = OpenSslTarget.forConfig(code, platform, windows: windows);
  final local = options.path;
  if (local != null) output.dependencies.add(local);
  final cache = Directory.fromUri(input.outputDirectoryShared);
  final library = await buildCrypto(target, cache, localArchive: local);
  final directory = Directory.fromUri(input.outputDirectory);
  if (windows != null) {
    final dll = await windows.link(directory, library, platform.arch);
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
