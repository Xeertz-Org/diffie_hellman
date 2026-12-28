"""Prepare and refresh an isolated draft. Never merge a PR or rewrite a ref.

If dev changes the note generator, run `prepare.py refresh-notes` as the
maintainer from clean dev after master's workflow has updated the draft.
"""

import json
import os
import re
import subprocess
import sys

from plan import (
    MAIN,
    NATIVE,
    PACKAGES,
    POLICY,
    STATE,
    affected,
    ancestor,
    changed,
    exists,
    git,
    plan,
    read,
    require,
)


def api(endpoint, *, method=None, token=None, **data):
    command = [
        "gh",
        "api",
        "-H",
        "X-GitHub-Api-Version: 2026-03-10",
        f"repos/{os.environ['GITHUB_REPOSITORY']}/{endpoint}",
    ]
    if method:
        command.extend(["--method", method])
    if data:
        command.extend(["--input", "-"])
    return json.loads(
        subprocess.check_output(
            command,
            input=json.dumps(data).encode() if data else None,
            env={**os.environ, "GH_TOKEN": token} if token else None,
        )
    )


def tip(branch):
    return git("rev-parse", f"origin/{branch}").strip()


def proposal(branch, base):
    owner = os.environ["GITHUB_REPOSITORY"].split("/")[0]
    prs = api(f"pulls?state=open&base={base}&head={owner}:{branch}")
    require(len(prs) <= 1, "Several PRs match the release branch")
    return prs[0] if prs else None


def open_pr(branch, base, title, body, draft):
    if proposal(branch, base):
        return
    if os.getenv("GITHUB_ACTIONS") and not os.getenv("RELEASE_APP"):
        print(f"::notice::Open {branch} into {base} with python3 .github/release/prepare.py open")
        print(f"https://github.com/{os.environ['GITHUB_REPOSITORY']}/compare/{base}...{branch}")
        return
    pr = api("pulls", head=branch, base=base, title=title, body=body, draft=draft)
    print(pr["html_url"])


def review_packages(paths):
    if STATE in paths:
        return set()  # A version sync only copies release metadata.
    targets = affected(paths)
    if targets:
        return targets
    # Include standalone docs and tests without assigning a release impact.
    if any(path.startswith(PACKAGES[NATIVE]["path"]) for path in paths):
        targets.add(NATIVE)
    if "README.md" in paths or any(
        path.startswith(("test/", "example/", "tool/")) for path in paths
    ):
        targets.add(MAIN)
    return targets


def change_summary(start, source, packages, *, initial):
    # The first dev merge imported work since the published package on a second parent.
    history = "--ancestry-path" if initial else "--first-parent"
    commits = git("log", "--reverse", history, "--format=%H%x09%P%x09%s", f"{start}..{source}")
    groups = {name: [] for name in packages}
    other = []
    for line in commits.splitlines():
        sha, parents, title = line.split("\t", 2)
        match = re.search(r" \((#[0-9]+)\)$", title)
        # A branch merge would repeat all the imported changes.
        paths = changed(parents, sha) if len(parents.split()) == 1 else set()
        if not match and STATE in paths:
            continue  # Generated metadata without a pull request.
        item = f"- {match[1]} — {title[: match.start()]}" if match else f"- {sha[:12]} — {title}"
        selected = review_packages(paths).intersection(groups)
        if not selected:
            other.append(item)
        for name in selected:
            groups[name].append(item)

    sections = [
        f"### {name} {packages[name]}\n\n" + "\n".join(items)
        for name, items in groups.items()
        if items
    ]
    if other:
        sections.append("### Other changes\n\n" + "\n".join(other))
    return "\n\n".join(sections)


def prepare(*, open_only=False, refresh_notes=False):
    base, source = tip("master"), tip("dev")
    if refresh_notes:
        require(
            exists(base, STATE) and read(base, STATE) == read(source, STATE),
            "Sync versions first",
        )
    if not exists(base, ".github/release/policy.json"):
        print("Waiting for the release infrastructure on master.")
        return
    initial = not exists(base, STATE)
    if initial:
        start = POLICY["bootstrap"]["published"]
    else:
        previous = json.loads(read(base, STATE))
        if not exists(source, STATE) or read(base, STATE) != read(source, STATE):
            open_pr(
                "master",
                "dev",
                "chore(release): synchronize published versions",
                "## Summary\n\nBring the release metadata back to dev with a squash merge.\n\n"
                "## Changes\n\nPreserve development work and the published history.\n\n"
                "## Test plan\n\nReview the required checks.\n\n## Refs\n\n" + base,
                False,
            )
            return
        if (
            not git("diff", "--name-only", base, source)
            and not git("branch", "-r", "--list", "origin/release/" + base[:12]).strip()
        ):
            print("Development matches the published tree.")
            return
        start = previous["source"]
        require(ancestor(start, source), "Missing previous development history")

    release = plan(base, source)
    branch = release.branch
    pr = proposal(branch, "master")
    if pr and not pr["draft"]:
        print("The open release is frozen. New work remains on dev.")
        return
    body = (
        "## Summary\n\n"
        + release.title
        + "\n\n## Changes\n\n"
        + change_summary(start, source, release.state["packages"], initial=initial)
        + "\n\n## Test plan\n\nMark ready to run the platform checks. Use a merge commit to retain each development change. "
        "Merging authorizes publication of the versions above.\n\n## Refs\n\n"
        f"Source {source}\n\nBase {base}"
    )
    current = git("branch", "-r", "--list", "origin/" + branch).strip()
    old = tip(branch) if current else None
    if old:
        frozen = json.loads(read(old, STATE))
        require(
            frozen["base"] == base and ancestor(frozen["source"], source),
            "Refusing to rewind the candidate",
        )
    files = release.files
    tree_base, parents = source, [old or base, source]
    message = "chore(release): prepare the next package versions"
    if refresh_notes:
        # The workflow uses master's generator until the new one is released.
        require(
            old and pr and pr["head"]["sha"] == old
            and frozen == release.state
            and ancestor(base, old)
            and ancestor(source, old)
            and changed(source, old) == set(files),
            "Expected the current generated draft",
        )
        files = {key: value for key, value in files.items() if read(old, key) != value}
        require(
            files.keys() <= {p["path"] + "CHANGELOG.md" for p in PACKAGES.values()},
            "Only generated notes may change",
        )
        if not files:
            return
        tree_base, parents = old, [old]
        message = "chore(release): refresh generated notes"
    if refresh_notes or not old or frozen != release.state:
        require(not open_only, "Refresh the draft workflow before opening it")
        tree = api(
            "git/trees",
            base_tree=git("rev-parse", tree_base + "^{tree}").strip(),
            tree=[
                {"path": key, "type": "blob", "mode": "100644", "content": value}
                for key, value in files.items()
            ],
        )
        commit = api(
            "git/commits",
            tree=tree["sha"],
            parents=parents,
            message=message,
        )
        require(api("git/ref/heads/master")["object"]["sha"] == base, "master advanced")
        if refresh_notes:
            require(api("git/ref/heads/dev")["object"]["sha"] == source, "dev advanced")
        if old:
            # Re-read after creating objects. Only fast-forward a still-draft PR.
            latest = proposal(branch, "master")
            require(
                (not pr and not latest)
                or (latest and latest["draft"] and latest["head"]["sha"] == old),
                "The draft changed or was frozen",
            )
            api("git/refs/heads/" + branch, method="PATCH", sha=commit["sha"], force=False)
        else:
            api("git/refs", ref="refs/heads/" + branch, sha=commit["sha"])
    if refresh_notes:
        return
    if pr:
        if pr["title"] != release.title or pr["body"] != body:
            api("pulls/" + str(pr["number"]), method="PATCH", title=release.title, body=body)
    else:
        open_pr(branch, "master", release.title, body, True)


if __name__ == "__main__":
    refresh = sys.argv[1:] == ["refresh-notes"]
    local = sys.argv[1:] == ["open"] or refresh
    if local:
        os.environ["GITHUB_REPOSITORY"] = subprocess.check_output(
            ["gh", "repo", "view", "--json", "nameWithOwner", "--jq", ".nameWithOwner"], text=True
        ).strip()
        require(
            subprocess.check_output(["gh", "api", "user", "--jq", ".login"], text=True).strip()
            == POLICY["maintainer"],
            "Open proposals as the maintainer",
        )
        git("fetch", "--no-tags", "origin")
        if refresh:
            require(
                git("rev-parse", "HEAD").strip() == tip("dev") and not git("status", "--porcelain"),
                "Refresh from a clean checkout of the reviewed dev commit",
            )
    else:
        require(
            os.environ["GITHUB_REF"] in ("refs/heads/master", "refs/heads/dev"),
            "Unexpected workflow ref",
        )
    prepare(open_only=local and not refresh, refresh_notes=refresh)
