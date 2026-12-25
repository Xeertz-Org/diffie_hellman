"""Temporary Git history shared by the independent release suites."""

import os
import tempfile
import unittest
from pathlib import Path

from plan import git


class GitTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.addCleanup(os.chdir, Path.cwd())
        os.chdir(tmp.name)
        git("init", "-q", "-b", "dev")
        git("config", "user.name", "Test")
        git("config", "user.email", "test@example.invalid")
        git("config", "commit.gpgsign", "false")

    def ref(self, name, sha):
        git("update-ref", "refs/remotes/origin/" + name, sha)

    def commit(self, title, files):
        for key, value in files.items():
            path = Path(key)
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(value)
        git("add", ".")
        git("commit", "-qm", title)
        return git("rev-parse", "HEAD").strip()
