import 'dart:io';

import 'package:code_assets/code_assets.dart';

import 'native_target.dart';
import 'windows.dart';

/// OpenSSL Configure targets. Each binary is built for a single architecture.
final class OpenSslTarget {
  final List<String> options;
  final Map<String, String> environment;
  final String make;

  const OpenSslTarget._(
    this.options, [
    this.environment = const {},
    this.make = 'make',
  ]);

  // Emscripten uses OpenSSL's generic 32-bit C path. Its getentropy
  // implementation draws randomness from the browser's crypto.getRandomValues.
  static const wasm = OpenSslTarget._(
    [
      'linux-generic32',
      'no-asm',
      'no-threads',
      'no-engine',
      'no-sock',
      'no-dgram',
      'no-ssl',
      'no-ui-console',
      'no-secure-memory',
      'no-afalgeng',
      'no-stdio',
      '--with-rand-seed=getrandom',
      '-Oz',
      '-flto',
      '-fvisibility=hidden',
      '-ffunction-sections',
      '-fdata-sections',
    ],
    {
      'CC': 'emcc',
      'CXX': 'em++',
      'AR': 'emar',
      'RANLIB': 'emranlib',
      'NM': 'emnm',
      'SOURCE_DATE_EPOCH': '0',
    },
  );

  static OpenSslTarget forConfig(
    CodeConfig code,
    NativeTarget target, {
    WindowsTools? windows,
  }) {
    final os = target.os;
    final arch = target.arch;
    final name = target.configureName;
    if (os == OS.windows) {
      if (windows == null) throw StateError('Missing Windows toolchain.');
      return OpenSslTarget._(
        [name, '-Gy', '-Gw'],
        windows.environment,
        windows.bin.resolve('nmake.exe').toFilePath(),
      );
    }
    if (os == OS.macOS) {
      final version = _version(code.macOS.deploymentVersion);
      // Flutter can put Xcode's compiler on PATH without setting SDKROOT.
      return OpenSslTarget._(
        [name, '-mmacosx-version-min=$version'],
        const {'CC': 'xcrun --sdk macosx cc'},
      );
    }
    if (os == OS.iOS) {
      final version = _version(code.iOS.deploymentVersion);
      final sdk = code.iOS.targetSdk == IOSSdk.iPhoneOS
          ? 'iphoneos'
          : 'ios-simulator';
      return OpenSslTarget._([name, '-m$sdk-version-min=$version']);
    }

    final options = [name, '-fPIC', '-ffunction-sections', '-fdata-sections'];
    final compiler = code.cCompiler?.compiler;
    if (os == OS.android) {
      if (compiler == null) {
        throw StateError('The Android NDK compiler is required.');
      }
      // <ndk>/toolchains/llvm/prebuilt/<host>/bin/clang
      final bin = compiler.resolve('.');
      final ndk = bin.resolve('../../../../../');
      if (!File.fromUri(ndk.resolve('source.properties')).existsSync()) {
        throw StateError('Cannot find the Android NDK for $compiler.');
      }
      options.add('-D__ANDROID_API__=${code.android.targetNdkApi}');
      return OpenSslTarget._(options, {
        'ANDROID_NDK_ROOT': Directory.fromUri(ndk).path,
        'PATH': '${bin.toFilePath()}:${Platform.environment['PATH']}',
      });
    }
    if (OS.current != OS.linux || arch != Architecture.current) {
      throw UnsupportedError('Build Linux/$arch on a matching Linux host.');
    }
    // Match native_toolchain_c's default compiler on a Linux host.
    return OpenSslTarget._(options, {'CC': compiler?.toFilePath() ?? 'clang'});
  }

  static String _version(AppleVersion version) =>
      '${version.major}.${version.minor}.${version.patch}';
}
