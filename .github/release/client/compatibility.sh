#!/usr/bin/env bash
set -euo pipefail

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/old" "$tmp/forward" "$tmp/backward"
git archive "$1" | tar -xf - -C "$tmp/old"
(cd "$tmp/old" && dart pub get)
dart pub get
probe=.github/release/client/compatibility.dart
dart --packages="$tmp/old/.dart_tool/package_config.json" "$probe" "$tmp/forward"
dart --packages=.dart_tool/package_config.json "$probe" "$tmp/forward"
dart --packages=.dart_tool/package_config.json "$probe" "$tmp/backward"
dart --packages="$tmp/old/.dart_tool/package_config.json" "$probe" "$tmp/backward"
