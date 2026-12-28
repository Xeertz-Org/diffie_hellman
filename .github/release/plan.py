"""Deterministic release inputs. No network, credentials or worktree writes."""

import json
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path

POLICY = json.loads(Path(__file__).with_name("policy.json").read_text())
PACKAGES = POLICY["packages"]
MAIN, NATIVE = PACKAGES
STATE = ".github/release/state.json"
LEVELS = ("none", "patch", "minor", "major")
VERSION = re.compile(r"^version: (\d+\.\d+\.\d+)$", re.MULTILINE)
HEADER = re.compile(r"([a-z]+)\(([a-z0-9-]+)\)(!)?: ([a-z].*)")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], text=True)


def read(rev, path):
    return git("show", f"{rev}:{path}")


def exists(rev, path):
    return bool(git("ls-tree", "--name-only", rev, "--", path))


def ancestor(old, new):
    return (
        subprocess.run(["git", "merge-base", "--is-ancestor", old, new], check=False).returncode
        == 0
    )


def changed(old, new):
    return set(git("diff", "--no-renames", "--name-only", "-z", old, new).split("\0")) - {""}


def header(title, *, retained=False):
    if retained:
        title = re.sub(r" \(#[0-9]+\)$", "", title)
    match = HEADER.fullmatch(title)
    require(
        match
        and len(title) <= POLICY["max_header"]
        and title == title.rstrip()
        and not title.endswith(".")
        and not any(ord(c) < 32 for c in title),
        f"Expected type(scope)[!]: lowercase subject, at most {POLICY['max_header']} characters",
    )
    kind, scope, breaking, subject = match.groups()
    require(kind in POLICY["types"], f"Unsupported type {kind}")
    require(
        subject.split()[0]
        not in (
            "adds",
            "added",
            "changes",
            "changed",
            "fixes",
            "fixed",
            "implements",
            "implemented",
            "removes",
            "removed",
            "updates",
            "updated",
        ),
        "Use an imperative subject",
    )
    level = "major" if breaking else POLICY["types"][kind]
    return LEVELS.index(level), f"{scope}: {subject}"


def bump(version, level):
    require(
        re.fullmatch(r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)", version),
        f"Expected a stable version, got {version}",
    )
    major, minor, patch = map(int, version.split("."))
    if not level:
        return version
    if not major:
        return f"0.{minor + 1}.0" if level == 3 else f"0.{minor}.{patch + 1}"
    if level == 3:
        return f"{major + 1}.0.0"
    if level == 2:
        return f"{major}.{minor + 1}.0"
    return f"{major}.{minor}.{patch + 1}"


def affected(paths):
    result = set()
    for path in paths:
        package = NATIVE if path.startswith(PACKAGES[NATIVE]["path"]) else MAIN
        rel = path.removeprefix(PACKAGES[package]["path"])
        if rel.startswith(("lib/", "bin/", "hook/", "third_party/")) or rel in (
            "pubspec.yaml",
            ".pubignore",
            "LICENSE",
        ):
            result.add(package)
        if path == "tool/ecdh_worker.dart":
            result.add(NATIVE)
        if path == "tool/dh_worker.dart":
            result.add(MAIN)
    return result


def impacts(title, paths, *, retained=False):
    level, summary = header(title, retained=retained)
    touched = affected(paths)
    require(not touched or level, "Declare the package change with a release type")
    if not touched and level:
        for name, pkg in PACKAGES.items():
            if any(
                path.startswith(pkg["path"])
                and (name != MAIN or not path.startswith(("packages/", ".github/")))
                for path in paths
            ):
                touched.add(name)
    return {name: (level, summary) for name in touched if level}


def version(ref, name):
    text = read(ref, PACKAGES[name]["path"] + "pubspec.yaml")
    matches = VERSION.findall(text)
    require(len(matches) == 1, f"Missing or ambiguous version in {name}")
    return matches[0]


SUMMARY_SECTIONS = {3: "Breaking changes", 2: "Added", 1: "Changes"}
SECTIONS = (*SUMMARY_SECTIONS.values(), "Deprecated", "Migration")


def notes(items):
    lines = []
    for label in SECTIONS:
        summaries = [text for _, sections in items for text in sections.get(label, [])]
        if summaries:
            lines += [f"### {label}", ""] + [f"- {text}" for text in summaries] + [""]
    return "\n".join(lines)


def change_notes(source, sha, entries):
    """Use reviewed details from the frozen source, never to infer version impact."""
    path = f".github/release/notes/{sha}.json"
    details = json.loads(read(source, path)) if exists(source, path) else {}
    require(
        isinstance(details, dict) and details.keys() <= entries.keys(),
        f"Invalid packages: {path}",
    )
    for name, (level, summary) in entries.items():
        label = SUMMARY_SECTIONS[level]
        sections = details.get(name, {label: [summary]})
        require(
            isinstance(sections, dict)
            and label in sections
            and sections.keys() <= set(SECTIONS)
            and all(
                isinstance(lines, list)
                and lines
                and all(isinstance(s, str) and s and s == s.strip() and s.isprintable()
                        for s in lines)
                for lines in sections.values()
            ),
            f"Invalid release notes for {name}: {path}",
        )
        yield name, (level, sections)


def tag(name, value):
    return PACKAGES[name]["tag_prefix"] + value


@dataclass
class Plan:
    state: dict
    files: dict

    @property
    def title(self):
        names = [f"{name} {v}" for name, v in self.state["packages"].items()]
        return "Release " + (", ".join(names) or "repository maintenance")

    @property
    def branch(self):
        return "release/" + self.state["base"][:12]


def plan(base, source):
    """Fold each first-parent change once, starting at the previous frozen dev tip."""
    first = not exists(base, STATE)
    cursor = POLICY["bootstrap"]["source"] if first else json.loads(read(base, STATE))["source"]
    require(ancestor(cursor, source), "The last release source is missing from dev")
    items = {name: [] for name in PACKAGES}
    for sha in git("rev-list", "--first-parent", "--reverse", f"{cursor}..{source}").splitlines():
        parents = git("show", "-s", "--format=%P", sha).split()
        if len(parents) == 2 and ancestor(parents[1], base):
            continue  # Synchronization from master.
        require(len(parents) == 1, f"Unexpected development merge {sha}")
        title = git("show", "-s", "--format=%s", sha).rstrip("\n")
        paths = changed(parents[0], sha)
        if STATE in paths:
            require(read(sha, STATE) == read(base, STATE), "Unexpected release metadata on dev")
            continue
        entries = impacts(title, paths, retained=True)
        for name, entry in change_notes(source, sha, entries):
            items[name].append(entry)

    packages, files = {}, {}
    net = changed(base, source)
    net_packages = affected(net)
    for name, pkg in PACKAGES.items():
        path = pkg["path"]
        current = version(source, name)
        previous = pkg["previous"] if first else version(base, name)
        expected = pkg["initial"] if first else previous
        require(current == expected, f"{name} should remain at {expected} on dev until release")
        level = max((value for value, _ in items[name]), default=0)
        if not first and not (level and name in net_packages):
            continue
        target = bump(previous, max(level, 2 if first else 0)) if previous else expected
        if first and previous:
            require(target == expected, "Review breaking changes before the first release")
        packages[name] = target
        if target != current:
            spec = path + "pubspec.yaml"
            files[spec] = VERSION.sub(f"version: {target}", read(source, spec))
        log = path + "CHANGELOG.md"
        text = read(source, log)
        heading = f"## {target}\n\n"
        if first:
            require(text.startswith(heading), f"Missing first release notes in {log}")
            text = text[len(heading) :]
        if items[name]:
            files[log] = heading + notes(items[name]) + "\n" + text
    state = {"base": base, "source": source, "packages": packages}
    files[STATE] = json.dumps(state, indent=2) + "\n"
    return Plan(state, files)
