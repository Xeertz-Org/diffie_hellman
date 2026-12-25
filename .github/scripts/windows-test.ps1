# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
param([Parameter(Mandatory)][ValidateSet('x64', 'arm64')][string]$Architecture)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$env:OPENSSL = (Get-Command openssl.exe).Source
$candidate = 'build/candidate'
$archive = "$candidate/assets"
$dll = "$archive/libcrypto-windows-$Architecture.dll"
Copy-Item "$candidate/prebuilt.g.dart.txt" lib/src/hook/prebuilt.g.dart
Copy-Item "$candidate/web_assets.g.dart.txt" lib/src/third_party/web_assets.g.dart
Copy-Item "$archive/crypto.wasm", "$archive/runtime.mjs" lib/assets/
dart pub get
dart --packages=.dart_tool/package_config.json tool/prepare_release.dart --check $archive
@"

hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: local
      local_path: $archive
"@ | Add-Content pubspec.yaml
dart pub get
dart test -r expanded
dart run example/persistence.dart
dart build cli --output=build/cli --target=example/example.dart
$bundle = 'build/cli/bundle'
$files = @(Get-ChildItem $bundle -Recurse -Filter diffie_hellman_native.dll)
if ($files.Count -ne 1 -or (Get-FileHash $files[0].FullName).Hash -ne (Get-FileHash $dll).Hash) {
    throw 'The packaged DLL differs from the release candidate.'
}
& "$bundle/bin/example.exe"
