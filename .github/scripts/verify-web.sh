#!/usr/bin/env bash
# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
set -euo pipefail

# Independent source rebuild on the Linux x64 package verification runner.
[[ $(uname -sm) == 'Linux x86_64' ]]
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# Emscripten 7.0.5 from the upstream emsdk release index.
build=0c579737e35d4ae5609d3984dbda51ac113f7dff
sha256=7f9040402eddaa48a673ba1d4268a83b3271222fe6534d7d579f8607e715ebd0
curl -fsSL --retry 3 --proto '=https' \
  "https://storage.googleapis.com/webassembly/emscripten-releases-builds/linux/$build/wasm-binaries.tar.xz" \
  -o "$scratch/compiler.tar.xz"
printf '%s  %s\n' "$sha256" "$scratch/compiler.tar.xz" | sha256sum --check
tar -xJf "$scratch/compiler.tar.xz" -C "$scratch"
export PATH="$scratch/install/emscripten:$PATH" EM_CONFIG="$scratch/emscripten.config"
cat > "$EM_CONFIG" <<EOF
LLVM_ROOT = '$scratch/install/bin'
BINARYEN_ROOT = '$scratch/install'
NODE_JS = ['$(command -v node)']
EOF

# Pin the worker dependency without constraining apps or changing the checkout.
package=packages/diffie_hellman_native
mkdir -p "$scratch/repo/$package"
cp -R lib tool pubspec.yaml "$scratch/repo/"
cp -R "$package"/{lib,hook,tool,pubspec.yaml,pubspec_overrides.yaml} "$scratch/repo/$package/"
cd "$scratch/repo"
printf 'dependency_overrides:\n  web: 1.1.2\n' > pubspec_overrides.yaml
dart pub get
cd "$package"
dart pub get
dart --packages=.dart_tool/package_config.json tool/build_web.dart --check
