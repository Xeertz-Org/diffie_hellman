"""Bind a manual OpenSSL build to its reviewed inputs and immutable distribution."""

import os
import re
import sys
from pathlib import Path

from plan import NATIVE, PACKAGES, POLICY, ancestor, changed, exists, git, require
from prepare import api

PACKAGE = PACKAGES[NATIVE]["path"]
HOOK = PACKAGE + "lib/src/hook/"
PINS = HOOK + "prebuilt.g.dart"
WEB_PINS = PACKAGE + "lib/src/third_party/web_assets.g.dart"
GENERATED = {PINS, WEB_PINS, PACKAGE + "lib/assets/crypto.wasm", PACKAGE + "lib/assets/runtime.mjs"}
TAG = re.compile(r"libcrypto-ecdh-[0-9]+\.[0-9]+\.[0-9]+-r[1-9][0-9]*")
WORKFLOW = ".github/workflows/native-candidates.yml"
CONTROLS = [
    WORKFLOW,
    ".github/workflows/native-release.yml",
    ".github/release/native.py",
    ".github/scripts/native-release.sh",
    ".github/scripts/native-web.sh",
    ".github/scripts/windows-test.ps1",
]


def verify_package(tag):
    """Compare the exact binary inputs shipped to clients, independent of Dart edits."""
    require(TAG.fullmatch(tag), "Unexpected OpenSSL tag")
    files = [
        PACKAGE + "lib/assets",
        WEB_PINS,
        PACKAGE + "lib/src/third_party/openssl.record_use_mapping.g.dart",
        "tool/ecdh_worker.dart",
        "lib/src/web",
    ]
    ref = "refs/tags/" + tag
    require(git("tag", "--list", tag).strip() == tag, f"Fetch the binary release tag {tag}")
    # Pub accepts only the entry points under hook. The first binary tag predates the move.
    old = PACKAGE + "hook/src/"
    home = HOOK if exists(ref, PINS) else old
    moved = (PINS, HOOK + "openssl_source.dart")
    require(
        all(
            git("rev-parse", f"{ref}:{path.replace(HOOK, home)}") == git("hash-object", path)
            for path in moved
        )
        and not git("diff", "--name-only", ref, "--", *files)
        and not git("ls-files", "--others", "--", *files),
        f"Binary files or pins differ from {tag}. Publish and adopt a reviewed binary release.",
    )


def binary_tag(revision):
    require(re.fullmatch("[0-9a-f]{40}", revision), "Expected a full binary commit ID")
    prefix = "refs/remotes/origin/binary/"
    branches = git("for-each-ref", "--format=%(refname)", "--points-at", revision, prefix)
    tag = branches.strip().removeprefix(prefix)
    require(TAG.fullmatch(tag), "Expected the tip of exactly one binary/<tag> branch")
    require(not git("tag", "--list", tag), f"Binary tag {tag} already exists")
    require(
        not git("diff", "--name-only", "HEAD", revision, "--", *CONTROLS),
        "Use the protected build and release controls from master",
    )
    return tag


def candidate_source(reviewed):
    parents = git("show", "-s", "--format=%P", reviewed).split()
    require(len(parents) == 1, "Expected a single approval commit on the build source")
    updates = changed(parents[0], reviewed)
    require(
        PINS in updates
        and updates <= GENERATED
        and all(
            git("ls-tree", reviewed, "--", path).startswith("100644 blob ") for path in GENERATED
        ),
        "The review commit must change only the generated pins and browser files",
    )
    return parents[0]


def require_approval():
    rules = api("environments/native-release")["protection_rules"]
    reviewers = [
        reviewer
        for rule in rules
        if rule["type"] == "required_reviewers"
        for reviewer in rule["reviewers"]
    ]
    require(
        len(reviewers) == 1
        and reviewers[0]["type"] == "User"
        and reviewers[0]["reviewer"]["login"] == POLICY["maintainer"],
        "Require the maintainer's approval on the native-release environment",
    )


def require_build(run):
    require(
        run["path"] == WORKFLOW
        and run["event"] == "workflow_dispatch"
        and run["status"] == "completed"
        and run["conclusion"] == "success"
        and run["head_repository"]["full_name"] == os.environ["GITHUB_REPOSITORY"]
        and run["head_branch"] == "master"
        and run["actor"]["login"] == run["triggering_actor"]["login"] == POLICY["maintainer"]
        and ancestor(run["head_sha"], "HEAD")
        and not git("diff", "--name-only", run["head_sha"], "HEAD", "--", *CONTROLS),
        "Expected a successful maintainer build with the protected workflow",
    )


def candidate_artifact(candidate, source):
    require(re.fullmatch("[1-9][0-9]*", candidate), "Expected a build run ID")
    endpoint = "actions/runs/" + candidate
    require_build(api(endpoint))
    name = "release-candidate-" + source
    result = api(f"{endpoint}/artifacts?name={name}")
    artifacts = result["artifacts"]
    require(
        result["total_count"] == len(artifacts) == 1
        and artifacts[0]["name"] == name
        and not artifacts[0]["expired"]
        and str(artifacts[0]["workflow_run"]["id"]) == candidate,
        "Expected one unexpired artifact for the reviewed source",
    )
    return artifacts[0]["id"]


def authorize(revision, candidate=None):
    require(
        os.environ["GITHUB_REF"] == "refs/heads/master"
        and os.environ["GITHUB_REF_PROTECTED"] == "true"
        and os.environ["GITHUB_ACTOR"]
        == os.environ["GITHUB_TRIGGERING_ACTOR"]
        == POLICY["maintainer"],
        "Only the maintainer may dispatch from protected master",
    )
    tag = binary_tag(revision)
    outputs = {"tag": tag}
    if candidate is not None:
        require_approval()
        source = candidate_source(revision)
        outputs["artifact"] = candidate_artifact(candidate, source)
        outputs["source"] = source
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as out:
        for name, value in outputs.items():
            print(f"{name}={value}", file=out)


if __name__ == "__main__":
    command, value = sys.argv[1:]
    if command == "verify-package":
        verify_package(value)
    elif command == "build":
        authorize(value)
    elif command == "review":
        authorize(value, os.environ["CANDIDATE"])
    else:
        raise ValueError(f"Unknown command {command}")
