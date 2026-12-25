#!/usr/bin/env bash
# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
set -euo pipefail

suffix=.preview
if [[ ${1:-} == --release ]]; then
  suffix=
  shift
fi
[[ $# == 2 ]] || { echo "Usage: $0 [--release] <package> <output directory>" >&2; exit 1; }
case $1 in
  diffie_hellman) package=. ;;
  diffie_hellman_native) package=packages/diffie_hellman_native ;;
  *) echo "Unknown package: $1" >&2; exit 1 ;;
esac
out=$(cd "$2" && pwd -P)
root=$(git rev-parse --show-toplevel)
cd "$root"
if [[ -z $suffix ]]; then
  changes=$(git status --porcelain --untracked-files=all)
  [[ -z $changes ]] || { echo 'Release requires a clean checkout.' >&2; exit 1; }
fi

if [[ $package != . ]]; then
  (cd "$package" && dart pub get)
  tag=$(cd "$package" && dart --packages=.dart_tool/package_config.json tool/prepare_release.dart --tag)
  python3 .github/release/native.py verify-package "$tag"
  if [[ -z $suffix ]]; then
    bash .github/scripts/native-release.sh --verify-pub
  fi
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Pub walks up to the Git root for ignore rules. Stage outside Git so each
# package sees only its own .pubignore. Preserve the relative development path.
export COPYFILE_DISABLE=1
git ls-files --cached --others --exclude-standard -z -- \
  .pubignore pubspec.yaml CHANGELOG.md LICENSE README.md analysis_options.yaml \
  bin lib test example tool third_party packages/diffie_hellman_native |
  tar -cf - --null -T - | tar -xf - -C "$stage"

# Compare against the actual source tree, independent of Pub's ignore rules.
cd "$package"
git ls-files --cached --others --exclude-standard -- \
  CHANGELOG.md LICENSE README.md analysis_options.yaml pubspec.yaml \
  third_party/openssl/LICENSE.txt third_party/web/NOTICE.txt \
  lib/assets/dh.mjs lib/assets/crypto.wasm lib/assets/runtime.mjs bin/web.dart \
  'lib/*.dart' 'example/*.dart' \
  'test/*.dart' test/fixtures/faulty_worker.mjs \
  'hook/*.dart' 'tool/*.dart' | LC_ALL=C sort > "$stage/expected"
# Pub rejects any other Dart file under hook at upload. Its dry run does not.
if grep '^hook/' "$stage/expected" | grep -vxE 'hook/(build|link)\.dart'; then
  echo 'Keep build hook helpers under lib/src.' >&2
  exit 1
fi
cd "$stage/$package"
if [[ -z $suffix && $package != . ]]; then
  # Resolve the main package from Pub before shipping the native package.
  rm pubspec_overrides.yaml
fi
dart pub publish --dry-run
dart pub publish --to-archive="$stage/package.tar.gz"
mkdir "$stage/unpacked"
tar -xzf "$stage/package.tar.gz" -C "$stage/unpacked"
(cd "$stage/unpacked" && find . ! -type d | cut -c3- | LC_ALL=C sort) > "$stage/actual"
diff -u "$stage/expected" "$stage/actual"
while IFS= read -r file; do
  [[ -f $file && ! -L $file ]]
  cmp "$file" "$stage/unpacked/$file"
done < "$stage/expected"
mv "$stage/package.tar.gz" "$out/$1$suffix.tar.gz"
