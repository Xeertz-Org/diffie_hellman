"""Exercise the OpenSSL release boundary without a live publication."""

import os
from pathlib import Path
from unittest.mock import patch

import native
from git_fixture import GitTest
from plan import NATIVE, PACKAGES, POLICY, git


class BinaryReleaseTest(GitTest):
    def setUp(self):
        super().setUp()
        self.base = self.commit("published", {"README.md": "current"})
        self.source = self.commit("next binary", {"README.md": "next"})
        self.env = {
            "GITHUB_ACTOR": POLICY["maintainer"],
            "GITHUB_TRIGGERING_ACTOR": POLICY["maintainer"],
            "GITHUB_REF": "refs/heads/master",
            "GITHUB_REF_PROTECTED": "true",
            "GITHUB_OUTPUT": "output",
        }

    def test_binary_release_precedes_dart_adoption(self):
        tag = "libcrypto-ecdh-4.1.1-r2"
        branch = "binary/" + tag
        package = PACKAGES[NATIVE]["path"]
        pins = package + "lib/src/hook/prebuilt.g.dart"
        files = {
            package + "lib/src/third_party/openssl.record_use_mapping.g.dart": "symbols",
            package + "lib/src/hook/openssl_source.dart": "source",
            "tool/ecdh_worker.dart": "entry",
            "lib/src/web/module.dart": "loader",
        }
        outputs = {
            pins: "reviewed",
            package + "lib/assets/crypto.wasm": "module",
            package + "lib/assets/runtime.mjs": "worker",
            package + "lib/src/third_party/web_assets.g.dart": "hashes",
        }
        source = self.commit("prepare sources", files)
        self.ref(branch, source)
        self.assertEqual(native.binary_tag(source), tag)
        reviewed = self.commit("approve outputs", outputs)
        self.ref(branch, reviewed)
        git("switch", "-q", "--detach", self.base)
        self.assertEqual(native.binary_tag(reviewed), tag)
        self.assertEqual(native.candidate_source(reviewed), source)
        with self.assertRaises(ValueError):
            native.binary_tag(source)
        with self.assertRaisesRegex(ValueError, "Fetch"):
            native.verify_package(tag)
        git("tag", tag, reviewed)
        with self.assertRaisesRegex(ValueError, "already exists"):
            native.binary_tag(reviewed)
        git("switch", "-q", "--detach", reviewed)
        self.commit("change shared Dart code", {"lib/src/utils/bytes.dart": "updated"})
        native.verify_package(tag)
        for file in [*outputs, *files, package + "lib/assets/unexpected"]:
            with self.subTest(file=file):
                Path(file).write_text("different")
                with self.assertRaisesRegex(ValueError, "differ"):
                    native.verify_package(tag)
                if file in files or file in outputs:
                    git("restore", file)
                else:
                    Path(file).unlink()
        previous = git("rev-parse", "HEAD").strip()
        pin_only = self.commit("same browser pair", {pins: "next"})
        self.assertEqual(native.candidate_source(pin_only), previous)
        with self.assertRaisesRegex(ValueError, "differ"):
            native.verify_package(tag)
        mixed = self.commit("mixed approval", {pins: "new", "lib/keys.dart": "other"})
        with self.assertRaisesRegex(ValueError, "only the generated"):
            native.candidate_source(mixed)
        Path(pins).unlink()
        Path(pins).symlink_to("another-file")
        linked = self.commit("linked pins", {})
        with self.assertRaisesRegex(ValueError, "only the generated"):
            native.candidate_source(linked)

    def test_first_binary_release_keeps_its_original_paths(self):
        tag = "libcrypto-ecdh-4.1.1-r1"
        old = PACKAGES[NATIVE]["path"] + "hook/src/"
        names = ("prebuilt.g.dart", "openssl_source.dart")
        self.commit("binary", {old + name: name for name in names})
        git("tag", tag)
        for name in names:
            git("rm", "-q", old + name)
        self.commit("move helpers", {native.HOOK + name: name for name in names})
        native.verify_package(tag)
        for name in names:
            with self.subTest(name=name):
                Path(native.HOOK + name).write_text("different")
                with self.assertRaisesRegex(ValueError, "differ"):
                    native.verify_package(tag)
                git("restore", native.HOOK + name)

    def test_binary_dispatch_is_maintainer_only(self):
        branch = "binary/libcrypto-ecdh-4.1.1-r2"
        self.ref(branch, self.source)
        output = Path(self.env["GITHUB_OUTPUT"])
        with patch.dict(os.environ, self.env):
            for key, value in {
                "GITHUB_ACTOR": "other",
                "GITHUB_TRIGGERING_ACTOR": "other",
                "GITHUB_REF": "refs/heads/dev",
                "GITHUB_REF_PROTECTED": "false",
            }.items():
                with (
                    self.subTest(key=key),
                    patch.dict(os.environ, {key: value}),
                    self.assertRaisesRegex(ValueError, "maintainer"),
                ):
                    native.authorize(self.source)
            for ref in [self.base, self.source[:12], "HEAD"]:
                with self.subTest(ref=ref), self.assertRaises(ValueError):
                    native.authorize(ref)
            self.assertFalse(output.exists())
            native.authorize(self.source)
            self.assertEqual(output.read_text(), "tag=libcrypto-ecdh-4.1.1-r2\n")

        self.ref("binary/libcrypto-ecdh-4.1.1-r3", self.source)
        with self.assertRaisesRegex(ValueError, "exactly one"):
            native.binary_tag(self.source)
        self.ref("binary/libcrypto-ecdh-4.1.1-r3", self.base)
        self.commit("Dart release", {".github/release/state.json": "updated"})
        self.assertEqual(native.binary_tag(self.source), branch.removeprefix("binary/"))
        self.commit("new policy", {".github/scripts/native-web.sh": "updated"})
        with self.assertRaisesRegex(ValueError, "protected build"):
            native.binary_tag(self.source)

    def test_binary_draft_requires_the_maintainers_approval(self):
        owner = {"type": "User", "reviewer": {"login": POLICY["maintainer"]}}
        other = {"type": "User", "reviewer": {"login": "another"}}
        rule = {"type": "required_reviewers", "reviewers": [owner]}
        reviewed = self.commit("approve pins", {path: "reviewed" for path in native.GENERATED})
        tag = "libcrypto-ecdh-4.1.1-r2"
        self.ref("binary/" + tag, reviewed)
        output = Path(self.env["GITHUB_OUTPUT"])
        with (
            patch.dict(os.environ, self.env),
            patch.object(native, "api", return_value={"protection_rules": [rule]}),
            patch.object(native, "candidate_artifact", return_value=42) as artifact,
        ):
            for reviewers in [[], [other], [owner, other], [dict(owner, type="Team")]]:
                rule["reviewers"] = reviewers
                with (
                    self.subTest(reviewers=reviewers),
                    self.assertRaisesRegex(ValueError, "approval"),
                ):
                    native.authorize(reviewed, "7")
            artifact.assert_not_called()
            self.assertFalse(output.exists())
            rule["reviewers"] = [owner]
            native.authorize(reviewed, "7")
            artifact.assert_called_once_with("7", self.source)
            self.assertEqual(output.read_text(), f"tag={tag}\nartifact=42\nsource={self.source}\n")

    def test_binary_build_must_match_the_reviewed_source(self):
        actor = {"login": POLICY["maintainer"]}
        source = self.source
        run = {
            "event": "workflow_dispatch",
            "path": ".github/workflows/native-candidates.yml",
            "head_branch": "master",
            "head_sha": self.base,
            "head_repository": {"full_name": "example/repo"},
            "status": "completed",
            "conclusion": "success",
            "actor": actor,
            "triggering_actor": actor,
        }
        name = "release-candidate-" + source
        artifact = {"name": name, "expired": False, "id": 42, "workflow_run": {"id": 7}}

        def verify(build=run, files=None):
            def github(path):
                if path == "actions/runs/7":
                    return build
                self.assertEqual(path, "actions/runs/7/artifacts?name=" + name)
                items = [artifact] if files is None else files
                return {"total_count": len(items), "artifacts": items}

            with (
                patch.dict(os.environ, GITHUB_REPOSITORY="example/repo"),
                patch.object(native, "api", side_effect=github),
            ):
                return native.candidate_artifact("7", source)

        self.assertEqual(verify(), 42)
        for key, value in {
            "triggering_actor": {"login": "other"},
            "actor": {"login": "other"},
            "head_repository": {"full_name": "another/repo"},
            "head_branch": "dev",
            "path": ".github/workflows/ci.yml",
            "event": "push",
            "conclusion": "failure",
            "status": "in_progress",
        }.items():
            with self.subTest(key=key), self.assertRaises(ValueError):
                verify({**run, key: value})
        for items in [
            [],
            [artifact, artifact],
            [dict(artifact, expired=True)],
            [dict(artifact, name="release-candidate-" + self.base)],
            [dict(artifact, workflow_run={"id": 8})],
        ]:
            with self.subTest(files=items), self.assertRaises(ValueError):
                verify(files=items)
        self.commit("change build policy", {run["path"]: "updated"})
        with self.assertRaisesRegex(ValueError, "protected workflow"):
            verify()
