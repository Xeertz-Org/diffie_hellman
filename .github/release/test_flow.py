"""Exercise release history with isolated Git objects and no remote writes."""

import hashlib
import io
import json
import os
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import check
import prepare
import release
from git_fixture import GitTest
from plan import (
    MAIN,
    NATIVE,
    PACKAGES,
    POLICY,
    STATE,
    bump,
    git,
    header,
    impacts,
    plan,
    tag,
)


class PolicyTest(unittest.TestCase):
    def test_package_tag_boundaries(self):
        self.assertEqual(tag(MAIN, "2.2.0"), "v2.2.0")
        self.assertEqual(tag(NATIVE, "0.1.0"), "native-v0.1.0")
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp) / "output"
            env = {
                "PUBLISH": "true",
                "GITHUB_REF_PROTECTED": "true",
                "GITHUB_REF": "refs/tags/v2.2.0",
                "GITHUB_OUTPUT": str(output),
            }
            with (
                patch.dict(os.environ, env),
                patch.object(release, "ancestor", return_value=True),
                patch.object(release, "approved", return_value={MAIN: "2.2.0", NATIVE: "0.1.0"}),
            ):
                release.select("head", MAIN)
                self.assertIn("package=diffie_hellman\n", output.read_text())
                with self.assertRaises(ValueError):
                    release.select("head", NATIVE)
                for ref in [
                    "refs/heads/v2.2.0",
                    "refs/tags/v2.2.1",
                    "refs/tags/diffie_hellman-v2.2.0",
                    "refs/tags/native-v0.1.0",
                ]:
                    os.environ["GITHUB_REF"] = ref
                    with self.subTest(ref=ref), self.assertRaises(ValueError):
                        release.select("head", MAIN)
                os.environ.update(GITHUB_REF=env["GITHUB_REF"], GITHUB_REF_PROTECTED="false")
                with self.assertRaises(ValueError):
                    release.select("head", MAIN)

    def test_release_points_to_the_reviewed_tag(self):
        ref = tag(MAIN, "2.2.0")
        # GitHub can report the default branch when the tag was already created.
        metadata = {
            "target_commitish": "master",
            "tag_name": ref,
            "immutable": True,
            "draft": False,
            "prerelease": False,
            "assets": [{"name": MAIN + ".tar.gz", "state": "uploaded", "digest": "expected"}],
        }

        def api(endpoint):
            if endpoint == "git/ref/tags/" + ref:
                return {"object": {"sha": remote}}
            self.assertEqual(endpoint, "releases/tags/" + ref)
            return metadata

        with patch.object(release, "api", side_effect=api):
            remote = "reviewed"
            self.assertEqual(
                release.release_asset(ref, remote, MAIN + ".tar.gz")["digest"], "expected"
            )
            for key, bad in [
                ("tag_name", "v2.2.1"),
                ("immutable", False),
                ("draft", True),
                ("prerelease", True),
                ("assets", []),
                ("assets", [{"name": "other", "state": "uploaded"}]),
            ]:
                with (
                    self.subTest(key=key),
                    patch.dict(metadata, {key: bad}),
                    self.assertRaises(ValueError),
                ):
                    release.release_asset(ref, remote, MAIN + ".tar.gz")
            remote = "other"
            with self.assertRaises(ValueError):
                release.release_asset(ref, "reviewed", MAIN + ".tar.gz")

    def test_title_levels(self):
        for level, types in enumerate(
            ["docs test ci style chore", "fix perf refactor build revert", "feat"]
        ):
            for kind in types.split():
                with self.subTest(kind=kind):
                    title = kind + "(keys): encode keys"
                    self.assertEqual(header(title)[0], level)
                    self.assertEqual(header(title.replace("):", ")!:"))[0], 3)
                    self.assertEqual(header(title + " (#321)", retained=True), header(title))

    def test_malformed_headers(self):
        valid = "fix(keys): " + "x" * 61
        self.assertEqual(header(valid)[0], 1)
        for title in [
            valid + "x",
            "fix: abc",
            "unknown(x): omit",
            "ci(a): No",
            "feat(a): adds",
            "fix(): no",
            "fix(a): end.",
            "fix(a): foo\nbar",
        ]:
            with self.subTest(title=title), self.assertRaises(ValueError):
                header(title)

    def test_bump(self):
        for current, expected in {
            "2.3.4": ["2.3.4", "2.3.5", "2.4.0", "3.0.0"],
            "0.1.4": ["0.1.4", "0.1.5", "0.1.5", "0.2.0"],
        }.items():
            for level, new in enumerate(expected):
                self.assertEqual(bump(current, level), new)
                self.assertGreaterEqual(check.declared_level(current, new), level)

    def test_package_ownership(self):
        for path, expected in [
            ("lib/src/a.dart", MAIN),
            ("tool/ecdh_worker.dart", NATIVE),
            ("packages/diffie_hellman_native/hook/build.dart", NATIVE),
        ]:
            self.assertEqual(set(impacts("fix(key): repair", [path])), {expected})
            with self.assertRaises(ValueError):
                impacts("ci(key): repair", [path])
        self.assertFalse(impacts("docs(guide): explain", ["README.md"]))

    def test_platform_coverage_follows_release_inputs(self):
        native = PACKAGES[NATIVE]["path"]
        for path, suite in [
            ("README.md", "none"),
            (native + "CHANGELOG.md", "none"),
            ("lib/src/engines/dh_pkcs3_engine.dart", "desktop"),
            ("lib/assets/dh.mjs", "desktop"),
            ("lib/src/utils/bytes.dart", "desktop"),
            ("test/example_test.dart", "desktop"),
            ("example/session.dart", "desktop"),
            (native + "example/persistence.dart", "desktop"),
            ("pubspec.yaml", "full"),
            ("lib/src/engines/ecdh_engine.dart", "full"),
            ("lib/src/session/native_endpoint.dart", "full"),
            ("lib/src/third_party/openssl.g.dart", "full"),
            ("lib/src/native/openssl_provider.dart", "full"),
            (native + "lib/src/hook/prebuilt.g.dart", "full"),
            (native + "lib/assets/crypto.wasm", "full"),
            (native + "pubspec.yaml", "full"),
            (".github/release/client/mobile.sh", "full"),
            (".github/workflows/release-platforms.yml", "full"),
        ]:
            with self.subTest(path=path):
                paths = {"README.md", path}
                self.assertEqual(check.platform_suite("release", paths), suite)
                self.assertEqual(check.platform_suite("activation", paths), "full")
                for mode in ("draft", "development", "sync", "baseline"):
                    self.assertEqual(check.platform_suite(mode, paths), "none")
        self.assertEqual(
            check.platform_suite(
                "release", {"lib/diffie_hellman.dart", native + "hook/build.dart"}
            ),
            "full",
        )

    def test_api_report(self):
        self.assertEqual(check.api_level({"noChangesDetected": True}), 0)
        for breaking, expected in [(False, 2), (True, 3)]:
            item = {"type": "minor", "isBreaking": breaking, "changeDescription": "example"}
            group = "breakingChanges" if breaking else "nonBreakingChanges"
            self.assertEqual(check.api_level({group: {"children": [item]}}), expected)
        for invalid in [{}, {"unknown": True}, {"nonBreakingChanges": {"children": []}}]:
            with self.assertRaises(ValueError):
                check.api_level(invalid)

    def test_api_with_new_interface_and_real_removal(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            old, new = root / "old", root / "new"
            for package in (old, new):
                (package / "lib").mkdir(parents=True)
                (package / "pubspec.yaml").write_text(
                    "name: example_keys\nversion: 1.0.0\nenvironment:\n  sdk: ^3.9.0\n"
                )
            (old / "lib/keys.dart").write_text(
                "final class Keys { final int id = 1; final int count = 2; }"
            )
            source = new / "lib/keys.dart"
            for count, expected in [("final int count = 2;", 2), ("", 3)]:
                with self.subTest(count=count):
                    source.write_text(
                        "abstract interface class Identified { int get id; }\n"
                        "final class Keys implements Identified {\n"
                        "  @override final int id = 1;\n"
                        "  @override String toString() => '@override'; // @override\n"
                        f"  {count}\n}}\n"
                    )
                    self.assertEqual(check.compare_snapshots(old, new, root / "api.json"), expected)
                    prepared = source.read_text()
                    self.assertIn(
                        "@override String toString() => '@override'; // @override", prepared
                    )
                    self.assertNotIn("@override final", prepared)


class HistoryTest(GitTest):
    def setUp(self):
        super().setUp()
        self.base = self.commit(
            "published", {"pubspec.yaml": "version: 2.1.0\n", ".github/release/policy.json": "{}"}
        )
        self.ref("master", self.base)
        files = {}
        for pkg in PACKAGES.values():
            files[pkg["path"] + "pubspec.yaml"] = f"version: {pkg['initial']}\n"
            files[pkg["path"] + "CHANGELOG.md"] = f"## {pkg['initial']}\n\n- First\n"
        self.source = self.commit("previous history (#5)", files)
        self.ref("dev", self.source)
        override = patch.dict(POLICY["bootstrap"], source=self.source, published=self.base)
        override.start()
        self.addCleanup(override.stop)

    def test_draft_lists_package_and_repository_changes(self):
        native = PACKAGES[NATIVE]["path"]
        imported = git(
            "commit-tree",
            "HEAD^{tree}",
            "-p",
            self.base,
            "-p",
            self.source,
            "-m",
            "chore(release): align branches (#12)",
        ).strip()
        git("switch", "-qc", "imported", imported)
        POLICY["bootstrap"]["source"] = imported
        self.commit(
            "docs(keys): explain both packages (#6)",
            {"README.md": "main", native + "README.md": "native"},
        )
        self.commit(
            "build(native)!: remove `features` (#7)",
            {"README.md": "usage", native + "hook/build.dart": "native"},
        )
        source = self.commit("ci(checks): run tests (#8)", {".github/check": "check"})
        self.ref("dev", source)
        first = plan(self.base, source)
        git("switch", "-qc", "candidate")
        head = self.commit("prepare", first.files)
        self.ref(first.branch, head)
        draft = {"number": 21, "draft": True, "title": first.title, "body": "outdated"}
        with (
            patch.object(prepare, "proposal", return_value=draft),
            patch.object(prepare, "api") as api,
        ):
            prepare.prepare()
            api.assert_called_once()
            self.assertEqual(api.call_args.args, ("pulls/21",))
            draft["body"] = api.call_args.kwargs["body"]
            changes = draft["body"].split("## Changes\n\n")[1].split("\n\n## Test plan")[0]
            self.assertEqual(
                changes,
                f"### {MAIN} 2.2.0\n\n"
                "- #5 — previous history\n"
                "- #6 — docs(keys): explain both packages\n\n"
                f"### {NATIVE} 0.1.0\n\n"
                "- #5 — previous history\n"
                "- #6 — docs(keys): explain both packages\n"
                "- #7 — build(native)!: remove `features`\n\n"
                "### Other changes\n\n"
                "- #12 — chore(release): align branches\n"
                "- #8 — ci(checks): run tests",
            )
            api.reset_mock()
            prepare.prepare()
            api.assert_not_called()

    def test_detailed_notes_do_not_determine_versions_or_replace_other_changes(self):
        base = self.commit("prepare", plan(self.base, self.source).files)
        native = PACKAGES[NATIVE]["path"]
        change = self.commit(
            "feat(keys)!: support another curve (#8)",
            {"lib/keys.dart": "1", native + "lib/web.dart": "1"},
        )
        self.commit("fix(keys): preserve leading zeros", {"lib/keys.dart": "2"})
        path = f".github/release/notes/{change}.json"
        detail = {
            "Breaking changes": ["Update exhaustive switches."],
            "Added": ["Use another curve."],
            "Migration": ["Existing keys are valid."],
        }
        source = self.commit(
            "ci(release): describe the migration", {path: json.dumps({MAIN: detail})}
        )
        candidate = plan(base, source)
        self.assertEqual(candidate.state["packages"], {MAIN: "3.0.0", NATIVE: "0.2.0"})
        self.assertTrue(
            candidate.files["CHANGELOG.md"].startswith(
                "## 3.0.0\n\n### Breaking changes\n\n- Update exhaustive switches.\n\n"
                "### Added\n\n- Use another curve.\n\n### Changes\n\n- keys: preserve leading zeros\n\n"
                "### Migration\n\n- Existing keys are valid.\n\n## 2.2.0\n"
            )
        )
        self.assertIn(
            "### Breaking changes\n\n- keys: support another curve",
            candidate.files[native + "CHANGELOG.md"],
        )
        for invalid in ({"Added": ["No migration."]}, {"Breaking changes": ["Bad\n## 1.0.0"]}):
            tip = self.commit("ci(release): revise notes", {path: json.dumps({MAIN: invalid})})
            with self.assertRaises(ValueError):
                plan(base, tip)
        self.assertEqual(plan(base, source), candidate)

    def test_refresh_only_generated_notes_on_current_draft(self):
        base = self.commit("prepare", plan(self.base, self.source).files)
        self.ref("master", base)
        change = self.commit("feat(keys)!: add a curve", {"lib/keys.dart": "1"})
        details = {MAIN: {"Breaking changes": ["Update switches."], "Added": ["New curve."]}}
        source = self.commit(
            "ci(release): explain the change",
            {f".github/release/notes/{change}.json": json.dumps(details)},
        )
        self.ref("dev", source)
        candidate = plan(base, source)
        old = self.commit("prepare", {**candidate.files, "CHANGELOG.md": "old notes"})
        self.ref(candidate.branch, old)
        draft = {"number": 21, "draft": True, "head": {"sha": old}}
        with (
            patch.object(prepare, "proposal", return_value=draft) as proposal,
            patch.object(prepare, "api") as api,
        ):
            responses = [
                {"sha": "tree"}, {"sha": "new"}, {"object": {"sha": base}},
                {"object": {"sha": source}},
            ]
            api.side_effect = [*responses, {}]
            prepare.prepare(refresh_notes=True)
            expected = {
                "path": "CHANGELOG.md", "type": "blob", "mode": "100644",
                "content": candidate.files["CHANGELOG.md"],
            }
            self.assertEqual(api.call_args_list[0].kwargs["tree"], [expected])
            self.assertEqual(api.call_args_list[1].kwargs["parents"], [old])
            api.assert_called_with(
                "git/refs/heads/" + candidate.branch, method="PATCH", sha="new", force=False
            )
            api.side_effect = [*responses[:3], {"object": {"sha": "new-dev"}}]
            with self.assertRaisesRegex(ValueError, "dev advanced"):
                prepare.prepare(refresh_notes=True)
            api.side_effect = responses
            proposal.side_effect = [draft, {**draft, "draft": False}]
            with self.assertRaisesRegex(ValueError, "draft changed or was frozen"):
                prepare.prepare(refresh_notes=True)
            proposal.side_effect = None
            api.reset_mock()
            draft["draft"] = False
            prepare.prepare(refresh_notes=True)
            api.assert_not_called()
            draft["draft"] = True
            for path in ("lib/keys.dart", "pubspec.yaml"):
                git("switch", "-q", "--detach", old)
                bad = self.commit("unexpected", {path: "other"})
                self.ref(candidate.branch, bad)
                draft["head"]["sha"] = bad
                with self.assertRaises(ValueError):
                    prepare.prepare(refresh_notes=True)
                api.assert_not_called()

    def test_release_freeze_sync_and_next_cycle(self):
        first = plan(self.base, self.source)
        self.assertEqual(first.state["packages"], {MAIN: "2.2.0", NATIVE: "0.1.0"})
        git("switch", "-qc", "candidate")
        head = self.commit("prepare", first.files)
        git("switch", "-q", "dev")
        self.commit("fix(keys): correct export (#42)", {"lib/a.dart": "1"})
        tip = self.commit("feat(keys): support import", {"lib/b.dart": "2"})
        self.ref("dev", tip)
        self.assertEqual(check.verify(self.base, head), first)
        with (
            patch.object(prepare, "proposal", return_value={"draft": False}),
            patch.object(prepare, "api") as api,
        ):
            prepare.prepare()
            api.assert_not_called()
        self.ref("master", head)
        with patch.object(prepare, "open_pr") as request:
            prepare.prepare()
            self.assertEqual(request.call_args.args[:2], ("master", "dev"))
        self.commit("chore(release): synchronize published versions (#43)", first.files)
        source = self.commit(
            "fix(native): repair loader", {PACKAGES[NATIVE]["path"] + "hook/build.dart": "3"}
        )
        self.ref("dev", source)
        second = plan(head, source)
        self.assertEqual(second.state["packages"], {MAIN: "2.3.0", NATIVE: "0.1.1"})
        self.assertIn("keys: correct export", second.files["CHANGELOG.md"])
        self.assertNotIn("#42", second.files["CHANGELOG.md"])
        self.commit("prepare", second.files)
        candidate = git(
            "commit-tree", "HEAD^{tree}", "-p", head, "-p", source, "-m", "prepare"
        ).strip()
        self.ref(second.branch, candidate)
        with (
            patch.object(prepare, "proposal", return_value=None),
            patch.object(prepare, "open_pr") as request,
        ):
            prepare.prepare(open_only=True)
            recap = request.call_args.args[3]
        main, rest = recap.split(f"### {NATIVE} 0.1.1")
        native, other = rest.split("### Other changes")
        self.assertIn("#42 — fix(keys): correct export", main)
        self.assertIn(f"{source[:12]} — fix(native): repair loader", native)
        self.assertNotIn("#5", recap)
        self.assertNotIn("#43", main + native)
        self.assertIn("#43", other)
        git("switch", "-q", "--detach", candidate)
        self.assertEqual(check.verify(head, candidate), second)
        merged = git(
            "commit-tree", "HEAD^{tree}", "-p", head, "-p", candidate, "-m", "release"
        ).strip()
        pr = {
            "number": 1,
            "base": {"ref": "master"},
            "head": {"sha": candidate, "ref": second.branch},
            "merged_at": "2026-01-01",
            "merged": True,
            "merged_by": {"login": POLICY["maintainer"]},
        }
        with patch.object(release, "api", side_effect=[[pr], pr]):
            self.assertEqual(release.approved(merged), second.state["packages"])
        pr["merged_by"]["login"] = "another"
        with patch.object(release, "api", side_effect=[[pr], pr]), self.assertRaises(ValueError):
            release.approved(merged)
        altered = self.commit("tamper", {"lib/b.dart": "4"})
        with self.assertRaises(ValueError):
            check.verify(head, altered)
        altered = self.commit(
            "alter version", {"lib/b.dart": "2", "pubspec.yaml": "version: 9.0.0\n"}
        )
        with self.assertRaises(ValueError):
            check.verify(head, altered)

    def test_maintenance_and_independent_native_break(self):
        first = self.commit("prepare", plan(self.base, self.source).files)
        tip = self.commit("docs(keys): clarify usage", {"README.md": "docs"})
        self.assertEqual(plan(first, tip).state["packages"], {})
        self.assertEqual(
            prepare.change_summary(self.source, tip, {}, initial=False),
            f"### Other changes\n\n- {tip[:12]} — docs(keys): clarify usage",
        )
        tip = self.commit(
            "refactor(native)!: remove option", {PACKAGES[NATIVE]["path"] + "hook/build.dart": "1"}
        )
        packages = plan(first, tip).state["packages"]
        self.assertEqual(packages, {NATIVE: "0.2.0"})
        recap = prepare.change_summary(self.source, tip, packages, initial=False)
        self.assertIn(
            f"### {NATIVE} 0.2.0\n\n- {tip[:12]} — refactor(native)!: remove option", recap
        )
        self.assertNotIn(f"### {MAIN} ", recap)
        self.assertIn("docs(keys): clarify usage", recap)

    def test_release_uses_frozen_sources_without_generated_version_bumps(self):
        first = self.commit("prepare", plan(self.base, self.source).files)
        source = self.commit("fix(keys): correct export", {"lib/keys.dart": "1"})
        second = plan(first, source)
        self.assertIn("pubspec.yaml", second.files)
        head = self.commit("prepare", second.files)
        self.ref("dev", source)
        proposal = {
            "base": {"sha": first, "ref": "master"},
            "head": {"sha": head, "ref": second.branch, "repo": {"full_name": "example/repo"}},
            "draft": False,
            "title": second.title,
        }
        event = {
            "action": "ready_for_review",
            "pull_request": proposal,
            "repository": proposal["head"]["repo"],
        }
        with patch.object(check, "api_check"):
            self.assertEqual(
                check.workflow_checks(event),
                {"mode": "release", "suite": "desktop"},
            )

    def test_notes_are_editable_only_before_the_first_release(self):
        self.commit("docs(native): correct notes", {PACKAGES[NATIVE]["path"] + "CHANGELOG.md": "1"})
        repo = {"full_name": "example/repo"}
        event = {
            "pull_request": {
                "base": {"sha": self.source, "ref": "dev"},
                "head": {"sha": "HEAD", "ref": "docs/notes", "repo": repo},
                "title": "docs(native): correct notes",
            },
            "repository": repo,
        }
        self.assertEqual(check.validate(event), "development")
        git("switch", "-qc", "released", self.base)
        self.ref("master", self.commit("release", {STATE: "{}"}))
        git("switch", "-q", "dev")
        with self.assertRaisesRegex(ValueError, "owns the changelogs"):
            check.validate(event)

    def test_withdrawn_feature_refreshes_an_existing_draft(self):
        base = self.commit("prepare", plan(self.base, self.source).files)
        self.ref("master", base)
        added = self.commit("feat(client): add optional API", {"lib/sample.dart": "feature"})
        draft = plan(base, added)
        self.assertEqual(draft.state["packages"], {MAIN: "2.3.0"})
        git("switch", "-qc", "proposal")
        self.ref(draft.branch, self.commit("prepare", draft.files))
        git("switch", "-q", "dev")
        git("rm", "-q", "lib/sample.dart")
        git("commit", "-qm", "revert(client): withdraw optional API")
        reverted = git("rev-parse", "HEAD").strip()
        self.ref("dev", reverted)
        self.assertEqual(plan(base, reverted).state["packages"], {})
        with (
            patch.object(prepare, "proposal", return_value={"draft": True}),
            self.assertRaisesRegex(ValueError, "Refresh the draft"),
        ):
            prepare.prepare(open_only=True)

    def test_unapproved_or_conflicting_tag(self):
        with (
            patch.object(release, "approved", return_value={MAIN: "2.2.0"}),
            patch.object(release, "api") as api,
        ):
            api.side_effect = [
                [{"ref": "refs/tags/" + tag(MAIN, "2.2.0")}],
                {"object": {"sha": "different"}},
            ]
            with self.assertRaisesRegex(ValueError, "Tag already used"):
                release.dispatch(self.base)
            self.assertEqual(api.call_count, 2)
        with self.assertRaises(ValueError):
            release.dispatch(self.source)

    @patch("sys.stdout", new_callable=io.StringIO)
    def test_initial_native_archive_and_retry(self, output):
        package = Path(NATIVE + ".tar.gz")
        package.write_bytes(b"verified archive")
        summary = Path("summary")
        with (
            patch.object(release, "pub_info", return_value=None),
            patch.dict(
                os.environ,
                GITHUB_STEP_SUMMARY=str(summary),
                GITHUB_SERVER_URL="https://github.com",
                GITHUB_REPOSITORY="example/repo",
            ),
        ):
            self.assertFalse(release.should_publish(NATIVE, "0.1.0", package))
            self.assertIn("First publication", output.getvalue())
            text = summary.read_text()
            self.assertIn(f"releases/download/{tag(NATIVE, '0.1.0')}/{package.name}", text)
            self.assertIn(hashlib.sha256(package.read_bytes()).hexdigest(), text)
            self.assertIn(f"dart pub publish --from-archive={package.name}", text)
            # A first version refused by pub.dev is replaced by the next one.
            self.assertFalse(release.should_publish(NATIVE, "0.1.1", package))
            self.assertIn(tag(NATIVE, "0.1.1"), summary.read_text())

        with (
            patch.object(release, "pub_info", return_value={"versions": [{"version": "0.0.1"}]}),
            self.assertRaisesRegex(ValueError, "already exists"),
        ):
            release.should_publish(NATIVE, "0.1.0", package)

        def pack(path):
            with tarfile.open(path, "w:gz") as archive:
                archive.add("pubspec.yaml")

        pack("package.tar.gz")
        with (
            patch.object(release, "pub_info", return_value={"versions": [{"version": "2.2.0"}]}),
            patch.object(
                release.urllib.request, "urlretrieve", side_effect=lambda url, path: pack(path)
            ),
        ):
            self.assertTrue(release.should_publish(MAIN, "2.3.0", None))
            self.assertFalse(release.should_publish(MAIN, "2.2.0", "package.tar.gz"))
            Path("pubspec.yaml").write_text("different")
            with self.assertRaises(ValueError):
                release.should_publish(MAIN, "2.2.0", "package.tar.gz")
            self.assertIn("Already published and verified", output.getvalue())

    def test_dispatch_in_order_and_stop_on_error(self):
        calls = []
        tags = []

        def github(endpoint, **data):
            if endpoint.startswith("git/matching"):
                return []
            if endpoint == "git/refs":
                self.assertEqual(data["token"], "temporary")
                tags.append(data["ref"])
                return {}
            if endpoint.startswith("git/ref/"):
                return {"object": {"sha": self.base}}
            if endpoint.endswith("/dispatches"):
                self.assertNotIn("token", data)
                calls.append(data["inputs"]["package"])
                return {"workflow_run_id": 12, "html_url": "dry run"}
            self.assertEqual(endpoint, "actions/runs/12")
            return {"status": "completed", "conclusion": outcome}

        with (
            patch.object(
                release, "approved", return_value={NATIVE: "0.1.0", MAIN: "2.2.0"}
            ) as approved,
            patch.object(release, "api", side_effect=github),
            patch.object(release, "pub_info") as info,
            patch.object(release.time, "sleep"),
            patch.dict(os.environ, TAG_TOKEN="temporary"),
        ):
            outcome = "failure"
            with self.assertRaises(ValueError):
                release.dispatch(self.base)
            self.assertEqual(calls, [MAIN])
            info.assert_not_called()
            calls.clear()
            tags.clear()
            outcome = "success"
            previous = {"versions": [{"version": "2.1.0"}]}
            info.return_value = previous
            with self.assertRaisesRegex(TimeoutError, "2.2.0"):
                release.dispatch(self.base)
            self.assertEqual(calls, [MAIN])
            self.assertEqual(tags, ["refs/tags/v2.2.0"])
            calls.clear()
            tags.clear()
            info.reset_mock()
            info.side_effect = [previous, {"versions": [{"version": "2.2.0"}]}]
            release.dispatch(self.base)
            self.assertEqual(calls, [MAIN, NATIVE])
            self.assertEqual([c.args for c in info.call_args_list], [(MAIN,), (MAIN,)])
            for package in (MAIN, NATIVE):
                calls.clear()
                info.reset_mock()
                approved.return_value = {package: "2.3.0"}
                release.dispatch(self.base)
                self.assertEqual(calls, [package])
                info.assert_not_called()
