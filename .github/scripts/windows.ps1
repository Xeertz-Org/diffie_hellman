# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
param([Parameter(Mandatory)][ValidateSet('x64', 'arm64')][string]$Architecture)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
& "$vs\Common7\Tools\Launch-VsDevShell.ps1" -Arch $Architecture -HostArch $Architecture -SkipAutomaticLocation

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
Get-Command cl.exe, link.exe, nmake.exe, dumpbin.exe, openssl.exe
dart pub get
dart --packages=.dart_tool/package_config.json tool/build_native.dart "windows-$Architecture" build/candidate
$dll = "build/candidate/libcrypto-windows-$Architecture.dll"
dumpbin /nologo /dependents $dll
dumpbin /nologo /headers $dll | Select-String 'machine|DLL characteristics'
