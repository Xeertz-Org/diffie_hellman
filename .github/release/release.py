"""Publish only the packages approved in a maintainer's release merge."""

import hashlib
import json
import os
import subprocess
import sys
import tarfile
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

from check import verify
from plan import (
    MAIN,
    NATIVE,
    PACKAGES,
    POLICY,
    STATE,
    ancestor,
    git,
    read,
    require,
    tag,
)
from prepare import api


def approved(sha):
    base, head = git("show", "-s", "--format=%P", sha).split()
    release = verify(base, head)
    require(
        git("rev-parse", sha + "^{tree}") == git("rev-parse", head + "^{tree}"),
        "The merged tree differs from the checked candidate",
    )
    matches = [
        pr
        for pr in api(f"commits/{sha}/pulls")
        if pr["merged_at"]
        and pr["base"]["ref"] == "master"
        and pr["head"]["sha"] == head
        and pr["head"]["ref"] == release.branch
    ]
    require(len(matches) == 1, "Missing release pull request")
    pr = api("pulls/" + str(matches[0]["number"]))
    require(
        pr["merged"] and pr["merged_by"]["login"] == POLICY["maintainer"],
        "Only the maintainer's release merge authorizes publication",
    )
    return release.state["packages"]


def verify_tag(ref, sha):
    require(api("git/ref/tags/" + ref)["object"]["sha"] == sha, "Tag already used")


def dispatch(sha):
    require(ancestor(sha, "origin/master"), "Release must be in master history")
    packages = approved(sha)
    for name in (MAIN, NATIVE):
        if name not in packages:
            continue
        if name == NATIVE and MAIN in packages:
            wait_for_main(packages[MAIN])
        value = packages[name]
        ref = tag(name, value)
        refs = api(f"git/matching-refs/tags/{ref}")
        if not any(item["ref"] == "refs/tags/" + ref for item in refs):
            api("git/refs", ref="refs/tags/" + ref, sha=sha, token=os.environ.get("TAG_TOKEN"))
        verify_tag(ref, sha)
        run = api(
            "actions/workflows/pub-publish.yml/dispatches",
            ref=ref,
            inputs={"package": name, "publish": True},
        )
        print(run["html_url"], flush=True)
        for _ in range(180):
            time.sleep(15)
            status = api(f"actions/runs/{run['workflow_run_id']}")
            if status["status"] == "completed":
                require(status["conclusion"] == "success", f"Failed to release {name}")
                break
        else:
            raise TimeoutError(f"Check the existing run for {ref} before retrying")


def select(sha, name):
    require(name in PACKAGES, "Unexpected package")
    if os.environ["PUBLISH"] == "true":
        require(
            os.environ["GITHUB_REF_PROTECTED"] == "true" and ancestor(sha, "origin/master"),
            "Publication requires a protected tag on master",
        )
        ref = tag(name, approved(sha)[name])
        require(os.environ["GITHUB_REF"] == "refs/tags/" + ref, "Wrong release tag")
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        print("package=" + name, file=out)
        print("dir=" + (PACKAGES[name]["path"] or "."), file=out)


def contents(path):
    files = {}
    with tarfile.open(path, "r:gz") as archive:
        for entry in archive:
            if entry.isdir():
                continue
            key = entry.name.removeprefix("./")
            require(entry.isfile() and key not in files, "Unexpected archive member")
            files[key] = hashlib.sha256(archive.extractfile(entry).read()).digest()
    require("pubspec.yaml" in files, "Missing pubspec")
    return files


def pub_info(name):
    try:
        with urllib.request.urlopen(f"https://pub.dev/api/packages/{name}", timeout=30) as data:
            return json.load(data)
    except urllib.error.HTTPError as error:
        if error.code == 404 and name == NATIVE:
            return None
        raise


def has_version(info, value):
    return any(v["version"] == value for v in info["versions"])


def wait_for_main(value):
    # A successful upload can precede visibility to the native package resolver.
    for delay in (0, 5, 10, 20, 40, 60, 90):
        if delay:
            time.sleep(delay)
        if has_version(pub_info(MAIN), value):
            return
    raise TimeoutError(f"{MAIN} {value} is not available on pub.dev. Retry the original run.")


def first_native_notice(value, archive):
    print("::notice::First publication requires the maintainer to publish the verified archive.")
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        repo = os.environ["GITHUB_SERVER_URL"] + "/" + os.environ["GITHUB_REPOSITORY"]
        url = f"{repo}/releases/download/{tag(NATIVE, value)}/{archive.name}"
        digest = hashlib.sha256(archive.read_bytes()).hexdigest()
        with open(summary, "a") as out:
            print(
                f"## First publication of `{NATIVE} {value}`\n\n"
                f"Download [{archive.name}]({url}) and verify its SHA-256 digest "
                f"`{digest}`. Sign in as the maintainer and run "
                f"`dart pub publish --from-archive={archive.name}`.\n\n"
                f"Then follow [publisher setup]({repo}/blob/{tag(NATIVE, value)}/"
                "AGENTS.md#administration-and-recovery) for subsequent releases.",
                file=out,
            )


def should_publish(name, value, archive):
    info = pub_info(name)
    initial = name == NATIVE and value == PACKAGES[NATIVE]["initial"]
    if info is None:
        require(initial, "Missing native package on pub.dev")
        first_native_notice(value, archive)
        return False
    if not has_version(info, value):
        require(not initial, "The native package already exists without the expected first version")
        return True
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "published.tar.gz"
        urllib.request.urlretrieve(f"https://pub.dev/api/archives/{name}-{value}.tar.gz", path)
        require(contents(path) == contents(archive), "Published files differ from this build")
    print("Already published and verified", name, value)
    return False


def release_asset(ref, sha, filename):
    # GitHub ignores target_commitish for an existing tag. Follow the actual ref.
    verify_tag(ref, sha)
    metadata = api("releases/tags/" + ref)
    require(
        metadata["tag_name"] == ref
        and metadata["immutable"]
        and not metadata["draft"]
        and not metadata["prerelease"],
        "Unexpected GitHub release",
    )
    (asset,) = metadata["assets"]
    require(asset["name"] == filename and asset["state"] == "uploaded", "Unexpected release asset")
    return asset


def distribute(sha, name, directory):
    """Reuse the original immutable bytes on retry, even if gzip timestamps differ."""
    value = json.loads(read(sha, STATE))["packages"][name]
    ref = tag(name, value)
    archive = directory / (name + ".tar.gz")
    repo = os.environ["GITHUB_REPOSITORY"]
    verify_tag(ref, sha)
    endpoint = "releases/tags/" + ref
    found = subprocess.run(
        ["gh", "api", f"repos/{repo}/{endpoint}", "--silent"], check=False, capture_output=True
    )
    if found.returncode:
        require(b"404" in found.stderr, "Cannot check existing release")
        log = read(sha, PACKAGES[name]["path"] + "CHANGELOG.md")
        require(log.startswith(f"## {value}\n\n"), "Missing release notes")
        notes = log.split("\n", 2)[2].split("\n## ", 1)[0].strip()
        subprocess.run(
            [
                "gh",
                "release",
                "create",
                ref,
                archive,
                "--verify-tag",
                "--target",
                sha,
                "--title",
                f"{name} {value}",
                "--notes-file",
                "-",
                "--latest=" + str(name != NATIVE).lower(),
            ],
            input=notes,
            text=True,
            check=True,
        )
    asset = release_asset(ref, sha, archive.name)
    if found.returncode == 0:
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(
                ["gh", "release", "download", ref, "--dir", tmp, "--pattern", archive.name],
                check=True,
            )
            original = Path(tmp) / archive.name
            require(contents(original) == contents(archive), "Retry produced different files")
            archive.write_bytes(original.read_bytes())
    require(
        asset["digest"] == "sha256:" + hashlib.sha256(archive.read_bytes()).hexdigest(),
        "GitHub release digest mismatch",
    )
    publish = should_publish(name, value, archive)
    with open(os.environ["GITHUB_OUTPUT"], "a") as out:
        print("publish=" + str(publish).lower(), file=out)


if __name__ == "__main__":
    command, *args = sys.argv[1:]
    sha = os.environ["GITHUB_SHA"]
    if command == "dispatch":
        dispatch(sha)
    elif command == "select":
        select(sha, args[0])
    elif command == "distribute":
        distribute(sha, args[0], Path(args[1]))
    else:
        raise ValueError(command)
