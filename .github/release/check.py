"""Validate the proposed contract before merging and recheck the exact candidate."""

import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from plan import (
    LEVELS,
    NATIVE,
    PACKAGES,
    POLICY,
    STATE,
    VERSION,
    affected,
    ancestor,
    changed,
    exists,
    git,
    impacts,
    plan,
    read,
    require,
    version,
)


def platform_suite(mode, paths):
    """Keep mobile integration checks for changes that can affect the native client."""
    if mode == "activation":
        return "full"
    if mode != "release":
        return "none"
    packages = affected(paths)
    native = PACKAGES[NATIVE]["path"]
    integration = (
        "lib/src/native/",
        "lib/src/session/",
        "lib/src/engines/ecdh",
        "lib/src/third_party/openssl",
        "pubspec",
        native + "pubspec",
        native + "tool/",
        ".github/release/client/",
        ".github/release/check.py",
        ".github/workflows/ci.yml",
        ".github/workflows/release-platforms.yml",
        ".github/scripts/native-release.sh",
    )
    if NATIVE in packages or any(path.startswith(integration) for path in paths):
        return "full"
    examples_and_tests = ("test/", "example/", native + "test/", native + "example/")
    if packages or any(path.startswith(examples_and_tests) for path in paths):
        return "desktop"
    return "none"


def rebuild_web(mode, paths):
    # package.sh always verifies the transitive sources against the generated
    # manifest. A source change without a refreshed manifest fails that check.
    native = PACKAGES[NATIVE]["path"]
    inputs = (
        native + "lib/assets/",
        native + "lib/src/third_party/web_assets.g.dart",
        native + "tool/build_web.dart",
        native + "pubspec",
        "pubspec",
        "tool/ecdh_worker.dart",
        ".github/scripts/verify-web.sh",
    )
    return mode in ("activation", "development") and any(path.startswith(inputs) for path in paths)


def workflow_checks(event):
    mode = validate(event)
    pr = event["pull_request"]
    # Compare the frozen dev tree, excluding generated version bumps.
    source = json.loads(read(pr["head"]["sha"], STATE))["source"] if mode == "release" else "HEAD"
    paths = changed(pr["base"]["sha"], source)
    return {
        "mode": mode,
        "suite": platform_suite(mode, paths),
        "rebuild_web": str(rebuild_web(mode, paths)).lower(),
    }


def api_level(report):
    """Interpret dart_apitool's structured report. Reject unknown or empty output."""
    if report == {"noChangesDetected": True}:
        return 0
    require(
        report and set(report) <= {"breakingChanges", "nonBreakingChanges"},
        "Unrecognized API report",
    )

    def walk(node):
        if "children" in node:
            return max(walk(child) for child in node["children"])
        print(node["type"], node["changeDescription"])
        return 3 if node["isBreaking"] else LEVELS.index(node["type"])

    return max(walk(group) for group in report.values())


def compare_snapshots(old, new, report):
    tool = Path(__file__).resolve().with_name("api")
    subprocess.run(["dart", "run", "include_overrides.dart", old, new], cwd=tool, check=True)
    subprocess.run(
        [
            "dart",
            "run",
            "dart_apitool:main",
            "diff",
            "--old",
            old,
            "--new",
            new,
            "--version-check-mode",
            "none",
            "--report-format",
            "json",
            "--report-file-path",
            report,
            "--check-sdk-version",
        ],
        cwd=tool,
        check=True,
    )
    return api_level(json.loads(report.read_text())["report"])


def api_check(base, name, declared):
    path = PACKAGES[name]["path"]
    if not exists(base, path + "pubspec.yaml"):
        require(name == NATIVE and declared >= 2, "New packages require a feature release")
        return
    with tempfile.TemporaryDirectory() as tmp:

        def snapshot(rev, name):
            root = Path(tmp).resolve() / name
            root.mkdir()
            # Resolve native path overrides inside each clean checkout.
            archive = subprocess.check_output(["git", "archive", rev])
            subprocess.run(["tar", "-x", "-C", root], input=archive, check=True)
            return root / path

        old = snapshot(base, "old")
        new = snapshot("HEAD", "new")
        level = compare_snapshots(old, new, Path(tmp) / "api.json")
        require(level <= declared, f"{name} requires {LEVELS[level]}, declared {LEVELS[declared]}")


def verify(base, head):
    state = json.loads(read(head, STATE))
    source = state["source"]
    require(
        re.fullmatch("[0-9a-f]{40}", source)
        and ancestor(source, "origin/dev")
        and ancestor(source, head)
        and ancestor(base, head),
        "Invalid release ancestry",
    )
    expected = plan(base, source)
    require(expected.state == state, "Release metadata differs from the frozen source")
    require(changed(source, head) == set(expected.files), "Unexpected candidate changes")
    for path, content in expected.files.items():
        require(read(head, path) == content, f"Unexpected changes in {path}")
        require(
            git("ls-tree", head, "--", path).startswith("100644 blob "),
            f"Expected a regular release file at {path}",
        )
    return expected


def declared_level(old, new):
    if old is None:
        return 2
    before, after = [tuple(map(int, v.split("."))) for v in (old, new)]
    if not before[0] and before != after:
        return 3 if before[:2] != after[:2] else 2
    return next((3 - i for i in range(3) if before[i] != after[i]), 0)


def validate(event):
    pr = event["pull_request"]
    base, head = pr["base"]["sha"], pr["head"]["sha"]
    branch, title = pr["head"]["ref"], pr["title"]
    trusted = pr["head"]["repo"]["full_name"] == event["repository"]["full_name"]
    paths = changed(base, "HEAD")
    bootstrap = not exists(base, ".github/release/policy.json")
    if pr["base"]["ref"] == "master":
        if bootstrap:
            require(trusted and branch == "ci/published-baseline", "Expected baseline PR")
            git(
                "diff",
                "--exit-code",
                POLICY["bootstrap"]["published"],
                "HEAD",
                "--",
                ".",
                ":!.github",
                ":!AGENTS.md",
                ":!CLAUDE.md",
            )
            return "baseline"
        release = verify(base, head)
        require(
            trusted and branch == release.branch and title == release.title,
            "Use the generated same-repository release PR",
        )
        require(
            git("rev-parse", "HEAD^{tree}") == git("rev-parse", head + "^{tree}"),
            "The proposed merge changes the verified tree",
        )
        require(
            pr["draft"] or event["action"] == "ready_for_review",
            "Only the Ready event can authorize this revision. Convert to draft and review the new revision.",
        )
        if not pr["draft"]:
            require(
                release.state["source"] == git("rev-parse", "origin/dev").strip(),
                "Refresh this draft before marking it ready",
            )
        for name, pkg in PACKAGES.items():
            previous = version(base, name) if exists(base, pkg["path"] + "pubspec.yaml") else None
            api_check(base, name, declared_level(previous, version(head, name)))
        return "draft" if pr["draft"] else "release"

    master = git("rev-parse", "origin/master").strip()
    if trusted and branch in ("master", "sync/" + master[:12]):
        require(branch != "master" or head == master, "Stale sync branch")
        allowed = {STATE} | {
            pkg["path"] + file
            for pkg in PACKAGES.values()
            for file in ("pubspec.yaml", "CHANGELOG.md")
        }
        require(
            STATE in paths and paths <= allowed and read("HEAD", STATE) == read(master, STATE),
            "A version sync must only bring back the released metadata",
        )
        for name, pkg in PACKAGES.items():
            log, spec = [pkg["path"] + key for key in ("CHANGELOG.md", "pubspec.yaml")]
            require(read("HEAD", log) == read(master, log), "Unexpected change to release notes")
            require(
                read("HEAD", spec)
                == VERSION.sub("version: " + version(master, name), read(base, spec)),
                "A version sync cannot change package dependencies",
            )
        return "sync"
    entries = impacts(title, paths)
    require(STATE not in paths, "Only generated releases may change release state")
    for name in PACKAGES:
        require(version(base, name) == version("HEAD", name), "Release automation owns versions")
        path = PACKAGES[name]["path"]
        require(path + "CHANGELOG.md" not in paths, "Release automation owns the changelogs")
        if any(f.startswith(path + "lib/") or f == path + "pubspec.yaml" for f in paths):
            api_check(base, name, entries.get(name, (0, ""))[0])
    if bootstrap:
        require(trusted and branch == "ci/release-flow", "Install the release policy first")
        return "activation"
    return "development"


if __name__ == "__main__":
    if len(sys.argv) > 1:
        verify(*sys.argv[1:])
    else:
        checks = workflow_checks(json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text()))
        with open(os.environ["GITHUB_OUTPUT"], "a") as out:
            for name, value in checks.items():
                print(f"{name}={value}", file=out)
                print(f"{name}={value}")
