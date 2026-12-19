"""Exercise hooks without touching the game repository's refs."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import verify


class QualityTests(unittest.TestCase):
    def test_log(self):
        for log in ("", "TEST_OKAY", "SCRIPT ERROR: failed\nTEST_OK", "TEST_FAIL\nTEST_OK"):
            with self.assertRaises(RuntimeError):
                verify.inspect_log(log, "TEST_OK")
        self.assertEqual(verify.inspect_log("TEST_OK count=1", "TEST_OK"), "TEST_OK count=1")

    def test_hooks(self):
        verify.OUT.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=verify.OUT) as folder:
            root = Path(folder)

            def run(*args, expected=0):
                result = subprocess.run(args, cwd=root, capture_output=True, text=True)
                self.assertEqual(result.returncode, expected, result.stderr)
                if expected:
                    self.assertIn("main", result.stderr.lower())

            run("git", "init", "--initial-branch=main")
            (root / "tools").mkdir()
            installer = shutil.copy(verify.ROOT / "tools/install_guards.py", root / "tools")
            for _ in range(2):
                run(sys.executable, installer)
            for hook in ("pre-commit", "pre-merge-commit"):
                run("git", "hook", "run", hook, expected=1)
            run("git", "symbolic-ref", "HEAD", "refs/heads/dev/test")
            run("git", "hook", "run", "pre-commit")
            for dest, code in (("main", 1), ("dev/test", 0)):
                data = root / "refs.txt"
                data.write_text(f"refs/heads/dev/test {'1'*40} refs/heads/{dest} {'2'*40}\n")
                run("git", "hook", "run", "--to-stdin=" + str(data), "pre-push", expected=code)


if __name__ == "__main__":
    unittest.main()
