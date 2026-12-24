# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
param([Parameter(Mandatory)][ValidateSet('x64', 'arm64')][string]$Architecture)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
if ($Architecture -eq 'x64') {
    $version = '3.02'
    $archive = Join-Path $env:RUNNER_TEMP 'nasm.zip'
    Invoke-WebRequest "https://www.nasm.us/pub/nasm/releasebuilds/$version/win64/nasm-$version-win64.zip" -OutFile $archive
    if ((Get-FileHash $archive -Algorithm SHA256).Hash -ne '161d0bfaff53c2f9e9f3e69fd0672323ebabafd1268976a5cec11be92a19aee7') {
        throw 'NASM archive checksum mismatch.'
    }
    Expand-Archive $archive $env:RUNNER_TEMP -Force
    $env:PATH = "$env:RUNNER_TEMP\nasm-$version;$env:PATH"
    nasm -v
} else {
    clang-cl --version
}

dart --version
perl -v

@"

hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: source
"@ | Add-Content pubspec.yaml
dart pub get
dart run example/example.dart
dart run example/persistence.dart
dart build cli --output=build/cli --target=example/example.dart
./build/cli/bundle/bin/example.exe
