#!/usr/bin/env bash
# Copyright (c) 2022, Gabriele Schincaglia. See LICENSE for the BSD 3-Clause license.
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }

case "${1:-}" in
  --check|--publish|--verify|--verify-pub) ;;
  *) fail "Usage: $0 --check|--publish|--verify <native release tag> | --verify-pub" ;;
esac
mode=$1
repo=Xeertz-Org/diffie_hellman
root=$(git rev-parse --show-toplevel)
cd "$root/packages/diffie_hellman_native"
tool=(dart --packages=.dart_tool/package_config.json)
tag=$("${tool[@]}" tool/prepare_release.dart --tag)
if [[ $mode != --verify-pub || $# != 1 ]]; then
  [[ $# == 2 && $2 == "$tag" ]] || fail "Expected the native release tag $tag."
fi

require_immutable() {
  # GitHub requires administrative read access. Keep it out of Actions.
  gh api "repos/$repo/immutable-releases" | jq -e '.enabled == true' >/dev/null ||
    fail 'Check access and enable immutable releases before publishing.'
}

# Match native libraries, browser files, licenses, notices and checksums.
check_assets() {
  local remote
  remote=$(jq -er --arg head "$head" --arg tag "$tag" --argjson draft "$1" '
    select(.draft == $draft and .prerelease == false and .target_commitish == $head and .tag_name == $tag)
    | select($draft or .immutable == true)
    | select(all(.assets[]; .state == "uploaded" and (.digest | test("^sha256:[a-f0-9]{64}$"))))
    | .assets[] | (.digest | ltrimstr("sha256:")) + "  " + .name' | LC_ALL=C sort) || return 1
  [[ $remote == "$sums" ]]
}

# GitHub can make the release public before its attestation is available.
verify_attestation() {
  local delay
  for delay in 0 2 4 8 16; do
    if (( delay )); then
      echo "Release published. Retrying verification in ${delay}s." >&2
      sleep "$delay"
    fi
    gh release verify "$tag" --repo "$repo" && return 0
    [[ $mode == --publish ]] || return 1
  done
  fail "Release published. Check the attestation again with --verify $tag."
}

if [[ $mode == --check || $mode == --publish ]]; then
  require_immutable
  changes=$(git status --porcelain)
  [[ -z $changes ]] || fail 'Use a clean checkout of the reviewed revision.'
  head=$(git rev-parse HEAD)
  [[ $(gh api "repos/$repo/git/ref/heads/binary/$tag" --jq .object.sha) == "$head" ]] ||
    fail 'Expected the reviewed binary branch tip. Check the draft again.'
  "${tool[@]}" tool/build_web.dart --verify
  draft=$(gh release view "$tag" --repo "$repo" --json databaseId,isDraft,targetCommitish)
  id=$(jq -er --arg head "$head" 'select(.isDraft and .targetCommitish == $head) | .databaseId' <<< "$draft") ||
    fail 'Expected a draft from this revision.'
else
  head=$(gh api "repos/$repo/commits/$tag" --jq .sha)
fi

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
gh release download "$tag" --repo "$repo" --dir "$dir"
actual=$("${tool[@]}" tool/prepare_release.dart --check "$dir")
[[ $actual == "$tag" && ! -e "$dir/prebuilt.g.dart.txt" ]] || fail 'Unexpected tag or review file.'
sums=$(cd "$dir" && shasum -a 256 -- * | LC_ALL=C sort)

if [[ $mode == --check || $mode == --publish ]]; then
  "${tool[@]}" tool/build_native.dart --verify-local "$dir"
  gh api "repos/$repo/git/matching-refs/tags/$tag" |
    jq -e --arg tag "$tag" 'all(.[]; .ref != "refs/tags/" + $tag)' >/dev/null ||
    fail 'The release tag already exists.'
  require_immutable
  gh api "repos/$repo/releases/$id" | check_assets true ||
    fail 'The draft changed or has unverified assets.'
  echo "Verified draft $tag at $head."
  [[ $mode == --publish ]] || exit 0

  gh api --method PATCH "repos/$repo/releases/$id" \
    -f tag_name="$tag" -f target_commitish="$head" -F draft=false -f make_latest=false |
    check_assets false ||
    fail 'Check the release on GitHub before retrying. It may already be public.'
else
  gh api "repos/$repo/releases/tags/$tag" | check_assets false ||
    fail 'Expected an immutable release with exactly the reviewed assets.'
fi

verify_attestation
if [[ $mode == --verify-pub ]]; then
  "${tool[@]}" tool/build_native.dart --verify-pub "$tag"
else
  "${tool[@]}" tool/build_native.dart --verify-remote "$tag"
fi
