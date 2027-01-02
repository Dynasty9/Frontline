"""Clears away the raw films and test stills that tools/launch.py makes, so they don't fill the disk.

    python tools/takes.py                list what's kept, how big it is and when it goes
    python tools/takes.py clear          clear what's due now (launch.py does this after every rendered run)
    python tools/takes.py clear --all    clear everything on the list, however new
    python tools/takes.py keep PATH...   take files (or folders of them) off the list: they're never cleared

A minute of raw film is 400 MB and more, and the clip made from it is a hundredth of
that. launch.py writes down each film and still a rendered run leaves, and clears them:

    - raw films (and their sound and frames) a day after they were made, stills after three days;
    - sooner, oldest first, when they come to more than 3 GB together, or the disk has under 10 GB free;
    - never in the first two hours, so there's time to look at them and make the clip.

It only ever removes a file it wrote down itself, and only if it's still just as the
game left it. It leaves be:

    - anything changed, replaced or moved since;
    - anything in a checkout that git doesn't ignore (a still put straight into changelog/ or web/);
    - anything in the user's Desktop, Documents, Downloads, Movies, Videos or Pictures, but for
      the build folders of a checkout that's in there;
    - a run made with `launch.py --keep`, or by the `live` profile.

FL_TAKES=keep switches the clearing off; FL_TAKES_DIR is where the lists are kept (~/.frontline-takes).
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

FILMS = {".avi", ".ogv", ".wav"}
STILLS = {".png", ".jpg", ".jpeg", ".webp", ".exr"}
HOUR = 3600.0
FILM_LASTS = 24 * HOUR
STILL_LASTS = 72 * HOUR
GRACE = 2 * HOUR  # nothing newer than this goes, whatever the disk is like
MOST = 3e9  # bytes of them kept at once
LEAST_FREE = 10e9  # with less of the disk free than this, all but the newest go
THEIRS = ("Desktop", "Documents", "Downloads", "Movies", "Videos", "Pictures")


def lists_dir() -> Path:
	return Path(os.environ.get("FL_TAKES_DIR") or Path.home() / ".frontline-takes")


# -- what a run leaves -----------------------------------------------------------

def outputs(cmd: list[str]) -> list[Path]:
	"""The films and stills a command line names."""
	out = []
	for arg in cmd:
		path = Path(arg.split("=", 1)[1] if arg.startswith("--") and "=" in arg else arg)
		if path.is_absolute() and path.suffix.lower() in FILMS | STILLS:
			out.append(path)
	return out


def _left_by(path: Path) -> list[Path]:
	"""The files an output's name stands for: itself, several shots (NAME_2.png), a film's
	frames (NAME00000012.png) and its sound (NAME.wav)."""
	found = []
	try:
		for f in path.parent.iterdir():
			rest = f.stem[len(path.stem):] if f.stem.startswith(path.stem) else None
			same_kind = f.suffix.lower() in (path.suffix.lower(), ".wav")
			if same_kind and rest is not None and (rest == "" or rest.lstrip("_").isdigit()) and f.is_file() and not f.is_symlink():
				found.append(f)
	except OSError:
		pass
	return found


def write_down(cmd: list[str], since: float) -> None:
	"""Lists what a run that began at `since` (time.time()) has left."""
	films = "--write-movie" in cmd
	made = {}
	for path in outputs(cmd):
		frames = films and cmd[cmd.index("--write-movie") + 1] == str(path)
		for f in _left_by(path):
			st = f.stat()
			if st.st_mtime >= since - 2.0:  # (some disks keep time to two seconds)
				made[str(f)] = {"size": st.st_size, "mtime": st.st_mtime_ns, "film": frames or f.suffix.lower() in FILMS}
	if made:
		folder = lists_dir()
		folder.mkdir(parents=True, exist_ok=True)
		_save(folder / f"{time.time_ns()}-{os.getpid()}.json", made)


def _save(path: Path, files: dict) -> None:
	tmp = path.with_suffix(".tmp")
	tmp.write_text(json.dumps(files, indent=1), encoding="utf-8")
	os.replace(tmp, path)


# -- clearing them ---------------------------------------------------------------

def _may_go(path: Path) -> bool:
	"""Is it somewhere that raw takes go, not work of the repository's or the user's own folders?"""
	try:
		git = subprocess.run(["git", "-C", str(path.parent), "check-ignore", "-q", str(path)], capture_output=True).returncode
	except OSError:
		return False
	if git in (0, 1):
		return git == 0  # in a checkout: only what it ignores (build/)
	home = Path.home().resolve()
	return not any(path.resolve().is_relative_to(home / name) for name in THEIRS)


def kept() -> list[dict]:
	"""Every file on the lists that's still as the game left it, oldest first. Lists with none left go."""
	out = []
	for listed in sorted(lists_dir().glob("*.json")):
		try:
			files = json.loads(listed.read_text(encoding="utf-8"))
		except (OSError, ValueError):
			continue
		here = []
		for name, was in files.items():
			path = Path(name)
			try:
				st = path.lstat()
			except OSError:
				continue
			if st.st_size == was["size"] and st.st_mtime_ns == was["mtime"]:
				here.append({"path": path, "size": st.st_size, "made": st.st_mtime, "film": was["film"], "list": listed})
		if not here:
			listed.unlink(missing_ok=True)
		out += here
	# (overwritten and listed twice, it's one file)
	return sorted({str(t["path"]): t for t in out}.values(), key=lambda t: t["made"])


def due(takes: list[dict], now: float, free: float) -> list[dict]:
	"""Which of `takes` (oldest first) are to go, with `free` bytes left on the disk."""
	going = []
	total = float(sum(t["size"] for t in takes))
	for t in takes:
		age = now - t["made"]
		if age < GRACE:
			continue
		if age > (FILM_LASTS if t["film"] else STILL_LASTS) or total > MOST or free < LEAST_FREE:
			going.append(t)
			total -= t["size"]
			free += t["size"]
	return going


def _free(path: Path) -> float:
	try:
		return float(shutil.disk_usage(path).free)
	except OSError:
		return float("inf")


def clear(everything: bool = False) -> tuple[int, int]:
	"""Clears what's due (or all of it): how many files, and how many bytes."""
	takes = [t for t in kept() if _may_go(t["path"])]
	if everything:
		going = takes
	else:
		going = []
		disks: dict[int, list[dict]] = {}
		for t in takes:
			disks.setdefault(t["path"].parent.stat().st_dev, []).append(t)
		for on_it in disks.values():
			going += due(on_it, time.time(), _free(on_it[0]["path"].parent))
	count = size = 0
	for t in going:
		try:
			t["path"].unlink()
		except OSError:
			continue
		count += 1
		size += t["size"]
	return count, size


def after_run(cmd: list[str], since: float) -> None:
	"""launch.py's: writes down what a run left and clears what's due. Never fails a run."""
	if os.environ.get("FL_TAKES") == "keep":
		return
	try:
		write_down(cmd, since)
		count, size = clear()
		if count:
			print(f"takes.py: cleared {count} old raw films and stills, {size / 1e9:.1f} GB", file=sys.stderr)
	except Exception as e:  # noqa: BLE001  (tidying up must never lose somebody their run)
		print(f"takes.py: nothing cleared ({e})", file=sys.stderr)


def keep(paths: list[str]) -> int:
	"""Takes files, or all that's in folders, off the lists."""
	wanted = [Path(p).resolve() for p in paths]
	count = 0
	for listed in lists_dir().glob("*.json"):
		files = json.loads(listed.read_text(encoding="utf-8"))
		left = {n: was for n, was in files.items() if not any(Path(n).resolve().is_relative_to(w) for w in wanted)}
		count += len(files) - len(left)
		if len(left) < len(files):
			_save(listed, left)
	return count


def main(argv: list[str] | None = None) -> int:
	argv = sys.argv[1:] if argv is None else argv
	if argv[:1] == ["keep"] and len(argv) > 1:
		print(f"{keep(argv[1:])} files kept for good")
	elif argv in (["clear"], ["clear", "--all"]):
		count, size = clear("--all" in argv)
		print(f"cleared {count} files, {size / 1e9:.2f} GB")
	elif not argv:
		takes = kept()
		for t in takes:
			left = (FILM_LASTS if t["film"] else STILL_LASTS) - (time.time() - t["made"])
			says = f"goes in {max(0.0, left) / HOUR:.0f} h" if _may_go(t["path"]) else "stays"
			print(f"{t['size'] / 1e6:8.1f} MB  {says:12}  {t['path']}")
		print(f"{len(takes)} files, {sum(t['size'] for t in takes) / 1e9:.2f} GB")
	else:
		print(__doc__)
		return 2
	return 0


if __name__ == "__main__":
	sys.exit(main())
