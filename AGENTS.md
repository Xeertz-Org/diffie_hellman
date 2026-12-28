# Development and releases

Use this file for the release process. The machine-readable rules live in
[policy.json](.github/release/policy.json). Update the checks and tests with any policy change.
Only the maintainer named there may integrate changes on either protected branch.
Get explicit authorization before committing or pushing. Never rewrite a release ref.

## Development

Branch from `dev`. Open a pull request to `dev` and use **Squash and merge**.
Keep the proposed English title as the squash subject. Use the same convention
for individual commits. Use Summary, Changes, Test plan and Refs in the proposal.

Write `type(scope): imperative subject` or `type(scope)!: imperative subject`.
Use a lowercase scope and start the subject with a lowercase verb. No final
period. Limit the title to 72 characters before GitHub appends the pull request
number. Explain incompatible changes and migration steps in the description.

| Change | Example | Impact |
| --- | --- | --- |
| Incompatible change, any type with `!` | `feat(keys)!: require explicit encoding` | Major |
| New capability | `feat(session): support another key format` | Minor |
| Correction, performance, refactoring, build or rollback | `fix(keys): reject inconsistent input` | Patch |
| Documentation, tests, automation, formatting or maintenance | `ci(checks): verify package files` | None |

Use `fix`, `perf`, `refactor`, `build` or `revert` for the patch row and
`docs`, `test`, `ci`, `style` or `chore` for the last row. Changes under
library, hook, worker and executable paths or to package manifests require
a release type. Check the actual effect of the change, including behavior,
defaults and supported platforms. Automated interface comparison can detect
many incompatible signatures and additions. It cannot infer every behavior change.

The highest impact per changed package wins. For versions before 1.0,
compatible changes increment the patch and incompatible changes increment
the minor. Leave package versions, changelogs and release state to automation.
The handwritten notes can change only until the first automated release.
OpenSSL binary releases have an independent version and verification process.

## Checks

For automation changes, first run `dart pub get` in `.github/release/api`.
From the repository root run `python3 -m unittest discover -s .github/release -v`
and `actionlint .github/workflows/*.yml`. The API check compares public
fields in temporary copies, including those marked `@override`. In each
package run `dart pub get`, `dart analyze --fatal-infos` and `dart test`.
The required check also covers minimum Dart versions, browser builds,
examples, documentation, worker integrity and package previews.

### OpenSSL binaries

The twelve native libraries and the browser pair share one immutable
`libcrypto-ecdh-<OpenSSL version>-r<revision>` release. Its version is
independent of both Dart packages. A Dart proposal, merge or tag never
builds OpenSSL. The portable finite-field worker belongs to the main
Dart package and has no OpenSSL dependency.

Run both binary workflows manually from protected `master` as the maintainer.
Keep their controls on `master`. A binary update never needs the new files
on `dev` or `master` first.

1. Start `binary/<tag>` from `master`. Review the source archive, size,
   digest, bindings, build inputs, licenses and notices. Set the build
   revision in `tool/prepare_release.dart` inside the native package.
   Push the source commit with the existing generated files still in place.
2. Run **Native release candidates** with the full source commit ID.
   The read-only build produces all twelve libraries, `crypto.wasm` and
   `runtime.mjs`, tests the bundle and uploads `release-candidate-<source>`.
   Record the run ID. Review the checksums in `assets/SHA256SUMS`.
3. On that same branch, make a single child commit for the reviewed
   outputs. Copy `prebuilt.g.dart.txt` to `lib/src/hook/prebuilt.g.dart` and
   `web_assets.g.dart.txt` to `lib/src/third_party/web_assets.g.dart`.
   Copy both browser files from `assets/` to `lib/assets/`. These paths are
   relative to the native package. Commit only the changed outputs.
4. Push that commit. Run **Prepare native release** with the candidate run
   ID and the full review commit ID. Check both commits and the file digests
   in the summary. The workflow reproduces the browser pair independently
   and verifies the exact candidate. Approval in `native-release` allows
   creation of a draft targeting the review commit.
5. From a clean checkout of that commit, run `dart pub get` in the native
   package. From the repository root, run
   `bash .github/scripts/native-release.sh --check <tag>`. Inspect the draft
   before explicitly running the same command with `--publish`. Keep the
   branch until `--verify <tag>` succeeds. Never reuse a published tag.
6. Only then adopt the release through an ordinary `build(native)` proposal
   to `dev`. Bring over the matching inputs, generated files and documentation.
   Keep the package versions and changelogs under release automation.

Package previews need the binary tag in the checkout. They compare the
pins, OpenSSL source reference, exported symbols, browser files and dedicated
worker code with that tag. Shared Dart edits can reuse the tested runtime.
If a shared change must run inside the browser worker, release a new pair
before adopting it. Browser tests always exercise the distributed files.
Publication also checks the immutable GitHub release, its attestation,
licenses, file digests and all twelve default downloads.

### Platform coverage

When a release becomes ready, compare the frozen `dev` source with the last
release, excluding generated version bumps. The platform suite is mandatory
when selected. **Release platforms** also runs manually, defaulting to full.

| Changes | Extra checks before merge |
| --- | --- |
| Documentation or maintenance only | No platform jobs |
| Portable Dart code, examples or tests | Linux and Windows on x64 and ARM64, macOS Intel, Edge and Safari |
| Native package, platform integration, session code, dependencies or platform checks | All desktop targets including Apple Silicon, plus iOS simulators and Android emulators |

## Release

1. Each update to `dev` refreshes an isolated draft based on the last
   `master` revision. Review the diff, changelogs and package versions.
   To explain a change beyond its title, supply package sections in
   `.github/release/notes/<full dev commit ID>.json` before freezing.
   If `dev` changes the note generator, the maintainer can run
   `python3 .github/release/prepare.py refresh-notes` from the root of a clean
   `dev` checkout after **Prepare release proposal** succeeds. Review the
   generated changelog-only update and wait for fresh draft checks.
   If the release App is unavailable and Actions cannot open proposals, run
   `python3 .github/release/prepare.py open` as the maintainer from an
   authenticated checkout after **Prepare release proposal** succeeds.
   This opens the prepared proposal or the requested metadata sync.
2. **Ready for review** freezes the candidate and starts the required
   platform checks above. Later work stays on `dev`.
   A draft has only **Draft checks**. Only a tested ready revision gets
   **Required PR checks**. To revise it, convert back to draft, run
   **Prepare release proposal** on `master` and review again.
3. Use **Create a merge commit** into `master` to preserve the development
   history. This maintainer action authorizes publication. The release
   workflow verifies both parents and the merged tree, creates a protected
   tag per changed package, then dispatches the package workflow on that
   tag. When both packages change, the main version must appear on pub.dev
   before the native tag is created. A maintenance release creates no tags.
4. Review the version synchronization from `master` to `dev` and squash it.
   If dependencies conflict, use `sync/<first 12 characters of master>`
   based on `dev`. Bring over the exact state and changelogs and only the
   version lines from the released manifests. The checks reject other edits.

## Administration and recovery

For automatic proposal creation, install a private organization GitHub App
on this repository only. Grant contents and pull requests write permissions.
Use GitHub workload federation with one policy per workflow and protected
branch. Allow only push and workflow dispatch for these combinations.

| Workflow | Branches |
| --- | --- |
| `.github/workflows/release-pr.yml` | `dev`, `master` |
| `.github/workflows/release.yml` | `master` |

Set the repository variable `RELEASE_APP_CLIENT_ID`. Restrict creation of
both Dart tag families to the App with a separate ruleset. Never grant the
App a bypass for branch updates, tag changes or deletion. The package
workflow uses its own short-lived identity. Keep credentials out of Git.

Configure automated publishing in each pub.dev package's Admin tab.
Allow workflow dispatch for this repository on the corresponding tag pattern,
`v{{version}}` for the main package (for example `v2.2.0`) and
`native-v{{version}}` for the optional package.
Require the `pub-dev` environment on pub.dev and restrict the corresponding
GitHub environment to those tag families.
For the first native version, the package workflow summary provides the
verified archive link and its SHA-256 digest. Download the archive from
the GitHub Release, check the digest and run
`dart pub publish --from-archive=diffie_hellman_native.tar.gz` once with
the maintainer account. Transfer the package to the verified `xeertz.com`
publisher from its Admin tab. Enable automated publishing for subsequent
versions using the native tag pattern above. Never publish a preview.

For a preview run **Check or publish a Dart package** with publishing off.
After a failure, inspect the existing run first. Retry **Release approved
Dart packages** on the original `master` run. Retries check tag ownership,
archive contents and existing publication. Stop on any mismatch.
Never replace a published tag, version or release asset.
