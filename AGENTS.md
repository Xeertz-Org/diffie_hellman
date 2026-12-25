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
OpenSSL binary releases have an independent version and verification process.

## Checks

For automation changes, first run `dart pub get` in `.github/release/api`.
From the repository root run `python3 -m unittest discover -s .github/release -v`
and `actionlint .github/workflows/*.yml`. The API check compares public
fields in temporary copies, including those marked `@override`. In each
package run `dart pub get`, `dart analyze --fatal-infos` and `dart test`.
The required check also covers minimum Dart versions, browser builds,
examples, documentation, worker integrity and package previews.

### OpenSSL and platform coverage

The Dart and OpenSSL releases have separate lifecycles. Reuse the pinned
libcrypto release for ordinary Dart changes. Only **Native release candidates**
builds the twelve native libraries. Start that workflow manually for a new
binary revision. **Prepare native release** checks the reviewed candidate
and requires approval before creating a draft. Neither workflow runs when a
Dart version changes.

Every native package check verifies the browser files and their source
hashes. Changes to the generated manifest, browser assets, compiler inputs
or dependency manifests also require a clean OpenSSL WebAssembly rebuild
on the proposal to `dev`. The native candidate workflow repeats that build
independently. Publishing the native Dart package verifies the immutable
release, the browser files and all twelve downloads without recompiling OpenSSL.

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
`pub-diffie_hellman_native-v{{version}}` for the optional package.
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
