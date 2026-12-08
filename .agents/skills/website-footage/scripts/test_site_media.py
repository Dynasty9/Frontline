"""site_media.py status: when the website's footage counts as older than the game."""

from __future__ import annotations

import io
import json
import subprocess
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import site_media  # noqa: E402


def git(*args: str) -> str:
    return subprocess.run(["git", *args], cwd=site_media.REPO, capture_output=True, text=True, check=True).stdout.strip()


class Status(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = tempfile.TemporaryDirectory()
        self.real = site_media.STAMP
        site_media.STAMP = Path(self.dir.name) / "rendered.json"

    def tearDown(self) -> None:
        site_media.STAMP = self.real
        self.dir.cleanup()

    def status(self, stamp: dict | None) -> tuple[int, str]:
        if stamp is not None:
            site_media.STAMP.write_text(json.dumps(stamp), encoding="utf-8")
        out = io.StringIO()
        with redirect_stdout(out):
            code = site_media.status(None, strict=True)
        return code, out.getvalue()

    def test_never_rendered_is_stale(self) -> None:
        code, out = self.status(None)
        self.assertEqual(code, 1)
        self.assertIn("No rendered.json", out)

    def test_rendered_from_head_is_current(self) -> None:
        code, out = self.status({"commit": git("rev-parse", "HEAD"), "rendered": "2026-12-08"})
        self.assertEqual(code, 0, out)
        self.assertIn("current", out)

    def test_a_commit_off_this_branch_is_stale(self) -> None:
        code, out = self.status({"commit": "0" * 40, "rendered": "2026-12-08"})
        self.assertEqual(code, 1)
        self.assertIn("isn't in this branch's history", out)

    def test_game_commits_since_make_it_stale(self) -> None:
        # the newest commit that changed the game, and its parent
        spec = ["--", "."] + [f":(exclude){p}" for p in site_media.NOT_GAME]
        last = git("log", "-1", "--format=%H", "HEAD", *spec)
        if not last or not git("rev-list", "--max-count=1", "--skip=1", last):
            self.skipTest("needs a history with a game change (checkout with fetch-depth: 0)")
        code, out = self.status({"commit": last + "~1", "rendered": "2026-12-01"})
        self.assertEqual(code, 1, out)
        self.assertIn(last[:7], out)

    def test_not_strict_never_fails(self) -> None:
        out = io.StringIO()
        with redirect_stdout(out):
            self.assertEqual(site_media.status(None, strict=False), 0)


if __name__ == "__main__":
    unittest.main()
