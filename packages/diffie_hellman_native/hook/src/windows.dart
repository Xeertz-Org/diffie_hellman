// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:diffie_hellman_native/src/third_party/openssl.record_use_mapping.g.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

import 'native_target.dart';

/// Build hooks receive a filtered environment, even in a developer shell.
final class WindowsTools {
  WindowsTools._(this.bin, this.environment);

  final Uri bin;
  final Map<String, String> environment;

  static Future<WindowsTools> resolve(
    Architecture arch, [
    CCompilerConfig? compiler,
  ]) async {
    if (!Platform.isWindows) {
      throw UnsupportedError('Build Windows/$arch on a Windows host.');
    }
    final prompt =
        compiler?.windows.developerCommandPrompt ?? await _prompt(arch);
    final environment = await environmentFromBatchFile(
      prompt.script,
      arguments: prompt.arguments,
    );
    final variables = {
      for (final entry in [
        ...Platform.environment.entries,
        ...environment.entries,
      ])
        entry.key.toUpperCase(): entry.value,
    };
    if (variables['VSCMD_ARG_TGT_ARCH'] != arch.name) {
      throw StateError('Expected Visual C++ tools for Windows/$arch.');
    }
    // Process.run on Windows ignores the supplied PATH for executable lookup.
    for (final path in variables['PATH']!.split(';')) {
      if (path.isEmpty) continue;
      final bin = Directory(path).uri;
      if (await File.fromUri(bin.resolve('cl.exe')).exists()) {
        return WindowsTools._(bin, environment);
      }
    }
    throw StateError('Visual C++ compiler not found for Windows/$arch.');
  }

  static Future<DeveloperCommandPrompt> _prompt(Architecture arch) async {
    final drive = Platform.environment['SystemDrive'] ?? 'C:';
    final installer =
        Platform.environment['ProgramFiles(x86)'] ??
        '$drive/Program Files (x86)';
    final component = arch == Architecture.arm64 ? 'ARM64' : 'x86.x64';
    final result = await Process.run(
      '$installer/Microsoft Visual Studio/Installer/vswhere.exe',
      [
        '-latest',
        '-products',
        '*',
        '-requires',
        'Microsoft.VisualStudio.Component.VC.Tools.$component',
        '-property',
        'installationPath',
      ],
    );
    final path = (result.stdout as String).trim();
    if (result.exitCode != 0 || path.isEmpty) {
      throw StateError(
        'Install the Visual Studio C++ tools for Windows/$arch.',
      );
    }
    return DeveloperCommandPrompt(
      script: Directory(path).uri.resolve('Common7/Tools/VsDevCmd.bat'),
      arguments: [
        '-no_logo',
        '-arch=${arch.name}',
        '-host_arch=${Architecture.current.name}',
      ],
    );
  }

  // Export the same aliases as the Unix linkers without exposing libcrypto's API.
  Future<Uri> link(Directory directory, File library, Architecture arch) async {
    final dll = directory.uri.resolve(OS.windows.dylibFileName(libraryName));
    final result = await Process.run(
      bin.resolve('link.exe').toFilePath(),
      [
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
      ],
      environment: environment,
      workingDirectory: directory.path,
    );
    if (result.exitCode != 0) {
      throw StateError(
        'Failed to link ${library.path}: ${result.stdout}\n${result.stderr}',
      );
    }
    return dll;
  }
}
