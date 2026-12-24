import 'dart:ffi';

// Keep this independent of the hook so a missing library fails the tests.
bool get nativeHostSupported => const {
  Abi.androidArm,
  Abi.androidArm64,
  Abi.androidX64,
  Abi.iosArm64,
  Abi.iosX64,
  Abi.linuxArm64,
  Abi.linuxX64,
  Abi.macosArm64,
  Abi.macosX64,
  Abi.windowsArm64,
  Abi.windowsX64,
}.contains(Abi.current());
