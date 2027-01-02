"""Checks for tools/takes.py: python3 -m unittest discover -s tools -p 'test_takes.py'"""
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import takes  # noqa: E402

DAY = 24 * takes.HOUR


class TakesTest(unittest.TestCase):
	def setUp(self):
		tmp = tempfile.TemporaryDirectory()
		self.addCleanup(tmp.cleanup)
		self.root = Path(tmp.name).resolve()
		for it in (patch.dict(os.environ, {"FL_TAKES_DIR": str(self.root / "lists")}),
				patch.object(takes, "_free", return_value=1e12), patch.object(Path, "home", return_value=self.root / "home")):
			it.start()
			self.addCleanup(it.stop)

	def made(self, name: str, age: float = 0.0, size: int = 10) -> Path:
		"""A file the game left `age` seconds ago, written down."""
		path = self.root / name
		path.parent.mkdir(parents=True, exist_ok=True)
		path.write_bytes(b"x" * size)
		then = time.time() - age
		os.utime(path, (then, then))
		movie = ["--write-movie"] if path.suffix == ".avi" else []
		takes.write_down(["godot", *movie, str(path)], then)
		return path

	def test_old_films_go_before_old_stills(self):
		film, still = self.made("a.avi", 2 * DAY), self.made("a.png", 2 * DAY)
		new, older = self.made("new.avi", DAY / 2), self.made("older.png", 4 * DAY)
		self.assertEqual(takes.clear()[0], 2)
		self.assertEqual([film.exists(), older.exists(), still.exists(), new.exists()], [False, False, True, True])

	def test_all_a_run_leaves_is_written_down(self):
		began = time.time()
		for name in ("shot.png", "shot_1.png", "shot_2.png", "shot-mine.png", "film00000001.png", "film.wav"):
			(self.root / name).write_bytes(b"x")
		old = self.root / "shot_9.png"
		old.write_bytes(b"x")
		os.utime(old, (began - 100, began - 100))
		takes.write_down(["godot", "--write-movie", str(self.root / "film.png"), "--", f"--screenshot={self.root / 'shot.png'}"], began)
		self.assertEqual({t["path"].name: t["film"] for t in takes.kept()},
			{"shot.png": False, "shot_1.png": False, "shot_2.png": False, "film00000001.png": True, "film.wav": True})

	def test_only_what_it_wrote_down_and_nobody_touched(self):
		changed, mine = self.made("a.avi", 2 * DAY), self.root / "mine.avi"
		changed.write_bytes(b"cut shorter")
		mine.write_bytes(b"x")
		os.utime(mine, (1, 1))
		takes.clear(True)
		self.assertTrue(changed.exists() and mine.exists())

	def test_too_many_go_oldest_first_but_never_the_newest(self):
		with patch.object(takes, "MOST", 25):
			first, second, third, now = (self.made(f"{i}.avi", age) for i, age in enumerate((9 * takes.HOUR, 8 * takes.HOUR, 7 * takes.HOUR, 60)))
			takes.clear()
		self.assertEqual([p.exists() for p in (first, second, third, now)], [False, False, True, True])
		with patch.object(takes, "_free", return_value=1e9):
			takes.clear()
		self.assertEqual([third.exists(), now.exists()], [False, True])

	def test_the_repositorys_and_the_users_own_are_left_be(self):
		repo = self.root / "home/Documents/game"
		repo.mkdir(parents=True)
		subprocess.run(["git", "init", "-q", str(repo)], check=True)
		(repo / ".gitignore").write_text("build/\n")
		shown, raw = self.made("home/Documents/game/changelog/a.png", 9 * DAY), self.made("home/Documents/game/build/a.png", 9 * DAY)
		theirs, scratch = self.made("home/Desktop/a.png", 9 * DAY), self.made("home/out/a.png", 9 * DAY)
		takes.clear()
		self.assertEqual([p.exists() for p in (shown, raw, theirs, scratch)], [True, False, True, False])

	def test_kept_for_good(self):
		film, other = self.made("good/a.avi", 2 * DAY), self.made("b.avi", 2 * DAY)
		self.assertEqual(takes.keep([str(self.root / "good")]), 1)
		takes.clear()
		self.assertEqual([film.exists(), other.exists()], [True, False])


if __name__ == "__main__":
	unittest.main()
