// Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.

import 'package:code_assets/code_assets.dart';

const libraryName = 'diffie_hellman_native';
const assetName = '$libraryName.dart';

/// The target of the app, independent of the host and its compiler.
enum NativeTarget {
  androidArm(OS.android, Architecture.arm, 'android-arm'),
  androidArm64(OS.android, Architecture.arm64, 'android-arm64'),
  androidX64(OS.android, Architecture.x64, 'android-x86_64'),
  iosArm64(OS.iOS, Architecture.arm64, 'ios64-xcrun', IOSSdk.iPhoneOS),
  iosSimulatorArm64(
    OS.iOS,
    Architecture.arm64,
    'iossimulator-arm64-xcrun',
    IOSSdk.iPhoneSimulator,
  ),
  iosSimulatorX64(
    OS.iOS,
    Architecture.x64,
    'iossimulator-x86_64-xcrun',
    IOSSdk.iPhoneSimulator,
  ),
  linuxArm64(OS.linux, Architecture.arm64, 'linux-aarch64'),
  linuxX64(OS.linux, Architecture.x64, 'linux-x86_64'),
  macosArm64(OS.macOS, Architecture.arm64, 'darwin64-arm64'),
  macosX64(OS.macOS, Architecture.x64, 'darwin64-x86_64'),
  windowsArm64(OS.windows, Architecture.arm64, 'VC-WIN64-CLANGASM-ARM'),
  windowsX64(OS.windows, Architecture.x64, 'VC-WIN64A');

  const NativeTarget(this.os, this.arch, this.configureName, [this.sdk]);

  final OS os;
  final Architecture arch;
  final String configureName;
  final IOSSdk? sdk;

  static NativeTarget? forConfig(CodeConfig code) {
    final os = code.targetOS;
    final arch = code.targetArchitecture;
    final sdk = os == OS.iOS ? code.iOS.targetSdk : null;
    return values
        .where((t) => t.os == os && t.arch == arch && t.sdk == sdk)
        .firstOrNull;
  }

  String get id {
    final simulator = sdk == IOSSdk.iPhoneSimulator ? '-simulator' : '';
    return '${os.name}$simulator-${arch.name}';
  }

  // Only release downloads use libcrypto. Bundled libraries keep the package name.
  String get filename =>
      os == OS.windows ? 'libcrypto-$id.dll' : os.dylibFileName('crypto-$id');

  static const androidApi = 21;
  // The Apple Silicon simulator cannot target a runtime before iOS 14.
  int get iosVersion => this == iosSimulatorArm64 ? 14 : 12;
  static const macosVersion = 11;

  bool acceptsPrebuilt(CodeConfig code) =>
      code.sanitizer == null &&
      switch (os) {
        OS.android => code.android.targetNdkApi >= androidApi,
        OS.iOS => code.iOS.deploymentVersion.major >= iosVersion,
        OS.macOS => code.macOS.deploymentVersion.major >= macosVersion,
        _ => true,
      };
}
