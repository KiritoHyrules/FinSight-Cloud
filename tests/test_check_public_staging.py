import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "check_public_staging.py"


class PublicStagingTest(unittest.TestCase):
    def setUp(self):
        scratch = TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.script = self.root / "scripts" / SCRIPT.name
        self.script.parent.mkdir()
        shutil.copyfile(SCRIPT, self.script)
        self.nested = self.root / "nested"
        self.nested.mkdir()
        for name in ("KANBAN.md", "AGENTS.md"):
            (self.root / name).write_text("Test fixture\n", encoding="utf-8")
        self.git("init", "-q")
        self.git("add", "--", "KANBAN.md", "AGENTS.md", "scripts")

    def git(self, *args, input=None):
        return subprocess.run(
            ["git", *args], cwd=self.root, input=input, encoding="utf-8",
            capture_output=True, check=True,
        ).stdout.strip()

    def check_staging(self, cwd, status, alerts):
        result = subprocess.run(
            [sys.executable, str(self.script)], cwd=cwd, encoding="utf-8",
            env={**os.environ, "PYTHONIOENCODING": "utf-8"}, capture_output=True,
        )
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        self.assertEqual(result.stderr, "")
        lines = result.stdout.splitlines()
        self.assertEqual(lines[:-1], alerts)
        self.assertTrue(lines[-1].startswith(f"{len(alerts)} alertas auxiliares."))
        self.assertEqual(self.git("diff", "--cached", "--name-only"), self.staged_paths)

    def test_clean_staging_remains_accepted(self):
        self.staged_paths = self.git("diff", "--cached", "--name-only")
        self.check_staging(self.root, 0, [])

    def test_restricted_staged_path_is_detected_from_root_and_subdirectory(self):
        (self.root / "fixture.pdf").write_text("Synthetic fixture\n", encoding="utf-8")
        self.git("add", "--", "fixture.pdf")
        self.staged_paths = self.git("diff", "--cached", "--name-only")
        for cwd in (self.root, self.nested):
            with self.subTest(cwd=cwd):
                self.check_staging(cwd, 1, ["REVISAR: fixture.pdf: ruta o formato restringido"])

    def test_staged_symlink_mode_is_rejected_with_regular_worktree_file(self):
        oid = self.git("hash-object", "-w", "--stdin", input="synthetic-target")
        self.git("update-index", "--add", "--cacheinfo", f"120000,{oid},fixture.md")
        (self.root / "fixture.md").write_text("Regular fixture\n", encoding="utf-8")
        self.staged_paths = self.git("diff", "--cached", "--name-only")
        self.assertEqual(self.git("ls-files", "--stage", "--", "fixture.md"), f"120000 {oid} 0\tfixture.md")
        self.check_staging(self.root, 1, ["REVISAR: fixture.md: ruta o formato restringido"])
        self.assertEqual(self.git("ls-files", "--stage", "--", "fixture.md"), f"120000 {oid} 0\tfixture.md")
