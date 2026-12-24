param([string]$Architecture)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$env:FLUTTER_HOST_ARCH = $Architecture
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$root = $env:GITHUB_WORKSPACE.Replace('\','/')
$native = "$root/packages/diffie_hellman_native"
$dir = "$native/build/candidate"
$expected = (Get-FileHash "$dir/libcrypto-windows-$Architecture.dll").Hash
$flutterRoot = Join-Path $env:RUNNER_TEMP flutter
git clone --branch 3.50.4 --depth 1 https://github.com/flutter/flutter.git $flutterRoot
if ((git -C $flutterRoot rev-parse HEAD) -ne 'fd84ba6db81a704a5cc59ea539c3ecc244c930b3') {throw 'Unexpected Flutter version.'}
$env:PATH = "$flutterRoot\bin;$env:PATH"
flutter --version
Set-Location $env:RUNNER_TEMP
flutter create --platforms windows --empty --no-pub probe
Set-Location probe
@"
name: probe
environment:
  sdk: ^3.13.0
dependencies:
  flutter:
    sdk: flutter
  diffie_hellman:
    path: '$root'
  diffie_hellman_native:
    path: '$native'
hooks:
  user_defines:
    diffie_hellman_native:
      build_mode: local
      local_path: '$dir'
"@ | Set-Content pubspec.yaml
@'
import 'dart:io';
import 'dart:ffi';
import 'package:diffie_hellman/diffie_hellman.dart';
void main(){
 final file=File(Platform.environment['PROBE']!);
 try {
   for(final curve in EcdhCurve.values) {
     final a=EcdhEngine.generate(curve);
     final b=EcdhEngine.generate(curve);
     for(int i=0;i<32;i++) {
       final k=a.deriveKey(b.publicKey,salt: List.filled(32,i),info: [1,2,3]);
       final j=b.deriveKey(a.publicKey,salt: List.filled(32,i),info: [1,2,3]);
       if(k.toString()!=j.toString() || k.length!=32) throw StateError('exchange failed');
     }
     a.dispose();
     b.dispose();
   }
   file.writeAsStringSync('PASS ${Abi.current()}',flush:true);
   exit(0);
 } catch(e) {file.writeAsStringSync('FAILED $e',flush:true);exit(1);}
}
'@ | Set-Content lib/main.dart
flutter pub get
foreach ($mode in 'release','debug') {
    flutter build windows "--$mode" --no-pub
    $app = "build/windows/$Architecture/runner/$mode"
    $dll = @(Get-ChildItem $app -Filter diffie_hellman_native.dll -Recurse)
    if ($dll.Count -ne 1 -or (Get-FileHash $dll[0].FullName).Hash -ne $expected) { throw 'Incorrect Flutter DLL.' }
    $env:PROBE = "$env:RUNNER_TEMP\$mode.txt"
    $process = Start-Process "$app/probe.exe" -PassThru
    if (-not $process.WaitForExit(60000)) { throw 'Flutter failed to exit in time.' }
    $result = Get-Content $env:PROBE
    Write-Output "Flutter $mode $result"
    if ($result -ne "PASS windows_$Architecture" -or $process.ExitCode -ne 0) {throw 'Flutter check failed.'}
}
