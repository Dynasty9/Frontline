"""Launch the game for a test, using as little of the machine as that kind of test needs.

    python tools/launch.py PROFILE [options] [-- GAME ARGS...]
    python tools/launch.py --list

Profiles:

    sim    game logic: AI, scenarios, missions, the test port, multiplayer.
           Headless: no window, no graphics card, no sound. Stepped at a fixed
           1/30 s a frame, as fast as the computer goes.
    shot   a quick look: screenshots, interface layout, camera and key tests.
           Rendered in a hidden window, Low graphics, 1280x720, no sound, no FPS overlay.
    look   judging how something looks: as shot, but High graphics at 1600x900.
    film   footage players see (changelog, pull requests, the website): as look,
           but Cinematic graphics. Record every clip and picture with this.
    web    the browser build's look: the Compatibility renderer with per-vertex
           lighting (what a WebGL 2 browser draws; on Windows through ANGLE, as
           browsers there do), hidden window.
    live   a normal window on the desktop, with sound: for watching it yourself.

Every profile but `live` runs below normal CPU priority (so whatever else the
machine is doing comes first) and plays no sound.

Every run takes its turn in the machine-wide queue (tools/machine_queue.py):
rendered profiles one at a time on the whole computer, `sim` two at a time, each
capped to a share of the CPU and memory, waiting first for free memory and video
memory. It prints "queued behind ..." while another session's run has the turn.
`live` runs aren't queued (someone is watching).

The hidden window: Godot can't draw without a window, so on Windows the game is
started on a desktop of its own that is never switched to (CreateDesktop). The
graphics card draws it as usual, screenshots and movies come out whole, but
nothing appears on the user's screen, in the taskbar or in Alt-Tab, it never
takes the focus and never sees their keystrokes or mouse. (An off-screen
`--position` doesn't do it: Godot pulls the window back onto a screen and
focuses it; nor does `--wid`: the window shows for a second before it's
parented.) On Linux the game draws on a virtual X display (`xvfb-run`) when
there is one; on macOS it uses Godot's `--embedded` surface. Elsewhere it falls
back to a minimized, unfocusable window that `--offscreen` moves off the desktop
(it can show for a moment as it's restored).

The `web` profile's per-vertex lighting is a project setting with no command-line
switch, so it runs from a shadow of this checkout in the system temp folder: its
own `project.godot` and `override.cfg`, and links (junctions on Windows) to
everything else, `.godot` included. Nothing is copied or re-imported and edits in
the checkout are live.

A relative output path after `--` (`--screenshot=build/x.png`) is made absolute
against the folder you ran this from, since Godot changes into the project folder.

Options (before `--`):
    --godot PATH        the Godot 4.8 executable (else $GODOT, `godot` on the PATH,
                        or build/tools/godot here or in the main checkout)
    --res WxH           window size for rendered profiles
    --preset NAME       graphics preset (low, medium, high, ultra, cinematic)
    --max-fps N         cap rendered frames a second (0: no cap). Hidden windows default
                        to 60: off-screen runs rarely reach it, but it stops an idle
                        menu spinning the graphics card
    --scene PATH        run this scene instead of the game's main scene (--script PATH: a script)
    --engine=ARG        an extra engine argument (repeatable): --engine=--write-movie --engine=out.avi
    --priority P        low (default but for live) or normal
    --import            import the checkout first (needed after adding a class_name)
    --setting KEY=VALUE a project setting for this run only (repeatable), written to the
                        shadow's override.cfg: --setting rendering/lights_and_shadows/contact_shadow/enabled=true
    --timeout S         stop the game after S seconds of wall-clock time (exit 124;
                        the clock starts once the run has its turn). Queued runs
                        default to 1800, so a hung game can't hold the machine's
                        turn; --timeout 0 for none
    --no-queue          don't wait for a turn in the machine-wide queue, nor cap the run
    --window W          how a rendered profile hides its window: hidden (default) or
                        minimized (the fallback above, on any system)
    --keep              keep this run's raw film and stills: otherwise tools/takes.py clears films
                        a day after they were made and stills after three, sooner if the disk is short
    --dry-run           print the command and exit

Examples:
    python tools/launch.py sim -- --scenario=attack --seed=3 --stats=60 --quit-after=60
    python tools/launch.py shot -- --scenario=roster --seed=3 --focus=-84,24 --zoom=34 --screenshot=build/roster.png --shot-at=6 --quit-after=7
    python tools/launch.py look --res 1920x1080 -- --aivai --seed=3 --nohud --screenshot=build/a.png --shot-at=20 --quit-after=21
    python tools/launch.py web -- --scenario=naval --screenshot=build/naval-web.png --shot-at=10 --quit-after=11
    python tools/launch.py film --engine=--write-movie --engine=build/clip.avi --engine=--quit-after --engine=300 -- --scenario=roster

The exit code is the game's (a test run exits 1 when a script error happened).
"""

from __future__ import annotations

import argparse
import contextlib
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
import machine_queue  # noqa: E402
import mac_hidden  # noqa: E402
import takes  # noqa: E402

# the fallback hidden window: start minimized and unfocusable (main.gd's --offscreen moves it away)
MINIMIZED_OVERRIDE = """[display]

window/size/mode=1
window/size/borderless=true
window/size/no_focus=true
"""

# what a browser draws: per-vertex lighting (project.godot sets it for the web feature only)
WEB_OVERRIDE = """[rendering]

shading/overrides/force_vertex_shading=true
"""

PROFILES: dict[str, dict] = {
	"sim": {
		"about": "game logic, headless: no window, no graphics card, no sound",
		"engine": ["--headless", "--fixed-fps", "30"],
		"game": [],
	},
	"shot": {
		"about": "quick look in a hidden window: Low graphics, 1280x720, no sound",
		"hidden": True,
		"res": "1280x720",
		"preset": "low",
		"engine": ["--fixed-fps", "30", "--audio-driver", "Dummy"],
		"game": ["--perf=0"],
	},
	"look": {
		"about": "judging visuals in a hidden window: High graphics, 1600x900, no sound",
		"hidden": True,
		"res": "1600x900",
		"preset": "high",
		"engine": ["--fixed-fps", "30", "--audio-driver", "Dummy"],
		"game": ["--perf=0"],
	},
	"film": {
		"about": "footage for the changelog, pull requests and the website: Cinematic graphics, 1600x900, no sound",
		"hidden": True,
		"res": "1600x900",
		"preset": "cinematic",
		"engine": ["--fixed-fps", "30", "--audio-driver", "Dummy"],
		"game": ["--perf=0"],
	},
	"web": {
		"about": "the browser build's look in a hidden window: Compatibility renderer, per-vertex lighting",
		"hidden": True,
		"override": WEB_OVERRIDE,
		"res": "1600x900",
		# (on Windows through ANGLE on Direct3D 11, as Chrome and Edge draw WebGL there; the
		# native OpenGL driver draws Compatibility differently, and worse)
		"engine": ["--fixed-fps", "30", "--audio-driver", "Dummy", "--rendering-method", "gl_compatibility", "--render-thread", "safe",
			*(["--rendering-driver", "opengl3_angle"] if os.name == "nt" else [])],
		"game": ["--perf=0"],
	},
	"live": {
		"about": "a normal window on the desktop, with sound, normal priority",
		"res": "1600x900",
		"engine": [],
		"game": [],
		"priority": "normal",
	},
}

# never part of the game: left out of a shadow project (as are dot folders but .godot)
SKIP = {"web", "matchmaker", "docs", "design", "changelog", "installer",
	"node_modules", "export", "build", "native"}
OWN = {"project.godot", "override.cfg"}
QUEUED_TIMEOUT_S = 1800.0  # a queued run with no --timeout of its own is stopped after this
OUTPUT_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".exr", ".json", ".avi", ".ogv", ".wav", ".csv", ".txt", ".log"}


def find_godot(arg: str | None) -> str:
	for g in (arg, os.environ.get("GODOT"), shutil.which("godot"), shutil.which("godot4")):
		if g and (Path(g).exists() or shutil.which(g)):
			return g
	# the portable Godot under build/tools/godot, here or in a worktree's main checkout
	roots = [REPO]
	try:
		common = subprocess.run(["git", "rev-parse", "--git-common-dir"], cwd=REPO, capture_output=True, text=True).stdout.strip()
		if common:
			roots.append((REPO / common).resolve().parent)
	except OSError:
		pass
	pattern = "Godot_v4.8*_console.exe" if os.name == "nt" else "Godot_v4.8*"
	for root in roots:
		found = sorted((root / "build" / "tools" / "godot").glob(pattern))
		if found:
			return str(found[-1])
	sys.exit("No Godot: pass --godot PATH or set GODOT to your Godot 4.8 executable (the _console.exe on Windows).")


# -- the shadow project ------------------------------------------------------

def _link(src: Path, dst: Path) -> None:
	if os.name == "nt" and src.is_dir():
		import _winapi
		_winapi.CreateJunction(str(src), str(dst))  # no admin rights or developer mode needed
	elif os.name == "nt":
		try:
			os.link(src, dst)  # a hard link (same volume), else a copy
		except OSError:
			shutil.copy2(src, dst)
	else:
		os.symlink(src, dst, target_is_directory=src.is_dir())


def _unlink(p: Path) -> None:
	# removes the link only, never what it points at
	if p.is_dir() and not p.is_symlink():
		os.rmdir(p)
	else:
		p.unlink()


def _write_if_changed(path: Path, data: bytes) -> None:
	if path.exists() and path.read_bytes() == data:
		return
	tmp = path.with_name(f"{path.name}.{os.getpid()}.tmp")
	tmp.write_bytes(data)
	os.replace(tmp, path)


def settings_override(settings: list[str]) -> str:
	"""override.cfg lines for --setting KEY=VALUE pairs, one section each (a section
	given twice carries on where it left off)."""
	out = []
	for kv in settings:
		key, sep, value = kv.partition("=")
		section, slash, rest = key.strip().partition("/")
		if not sep or not slash or not rest:
			raise SystemExit(f"--setting wants SECTION/KEY=VALUE, not {kv!r}")
		out.append(f"[{section}]\n\n{rest}={value.strip()}\n")
	return "\n".join(out)


def shadow(override: str) -> Path:
	"""A shadow of this checkout with its own override.cfg, brought up to date."""
	key = hashlib.sha1((str(REPO).lower() + "\n" + override).encode()).hexdigest()[:12]
	root = Path(tempfile.gettempdir()) / "frontline-launch" / key
	root.mkdir(parents=True, exist_ok=True)
	want = {p.name: p for p in REPO.iterdir()
		if p.name not in SKIP and p.name not in OWN and (not p.name.startswith(".") or p.name == ".godot")}
	for p in root.iterdir():
		if p.name in OWN or p.name.endswith(".tmp"):
			continue
		src = want.get(p.name)
		# gone from the checkout, or a file the checkout has since replaced
		if src is None or (src.is_file() and not os.path.samefile(p, src) and p.read_bytes() != src.read_bytes()):
			_unlink(p)
	for name, src in want.items():
		if not os.path.lexists(root / name):
			_link(src, root / name)
	_write_if_changed(root / "project.godot", (REPO / "project.godot").read_bytes())
	_write_if_changed(root / "override.cfg", override.encode())
	return root


# -- the hidden desktop (Windows) --------------------------------------------

HIDDEN_DESKTOP = "FrontlineHidden"


class DesktopProcess:
	"""A process started on a desktop of its own that is never shown (CreateDesktop).

	Godot can't draw without a window, but a window on another desktop is drawn by
	the graphics card as usual and never appears on the user's screen, in the taskbar
	or in Alt-Tab, never takes the focus and never sees their keystrokes. (An off-screen
	--position doesn't do it: Godot pulls the window back onto a screen and focuses it;
	nor does --wid: the window shows for a second or so before it's parented.) The
	game's output comes through on this process's own stdout and stderr."""

	def __init__(self, cmd: list[str], cwd: str, priority_class: int, slot: machine_queue.Slot | None = None) -> None:
		import ctypes
		from ctypes import wintypes
		self._k32 = k32 = ctypes.windll.kernel32
		u32 = ctypes.windll.user32
		u32.CreateDesktopW.restype = wintypes.HANDLE
		u32.CreateDesktopW.argtypes = [wintypes.LPCWSTR, wintypes.LPCWSTR, ctypes.c_void_p, wintypes.DWORD,
			wintypes.DWORD, ctypes.c_void_p]
		# (opens the desktop if another launch made it; it goes when its last user closes it)
		self._desktop = u32.CreateDesktopW(HIDDEN_DESKTOP, None, None, 0, 0x10000000, None)  # GENERIC_ALL
		if not self._desktop:
			raise OSError(ctypes.GetLastError(), "CreateDesktop failed")

		class StartupInfo(ctypes.Structure):
			_fields_ = [("cb", wintypes.DWORD), ("lpReserved", wintypes.LPWSTR), ("lpDesktop", wintypes.LPWSTR),
				("lpTitle", wintypes.LPWSTR), ("dwX", wintypes.DWORD), ("dwY", wintypes.DWORD),
				("dwXSize", wintypes.DWORD), ("dwYSize", wintypes.DWORD), ("dwXCountChars", wintypes.DWORD),
				("dwYCountChars", wintypes.DWORD), ("dwFillAttribute", wintypes.DWORD), ("dwFlags", wintypes.DWORD),
				("wShowWindow", wintypes.WORD), ("cbReserved2", wintypes.WORD), ("lpReserved2", ctypes.c_void_p),
				("hStdInput", wintypes.HANDLE), ("hStdOutput", wintypes.HANDLE), ("hStdError", wintypes.HANDLE)]

		class ProcessInfo(ctypes.Structure):
			_fields_ = [("hProcess", wintypes.HANDLE), ("hThread", wintypes.HANDLE), ("dwProcessId", wintypes.DWORD),
				("dwThreadId", wintypes.DWORD)]

		k32.GetStdHandle.restype = wintypes.HANDLE
		k32.GetCurrentProcess.restype = wintypes.HANDLE
		k32.DuplicateHandle.argtypes = [wintypes.HANDLE, wintypes.HANDLE, wintypes.HANDLE, ctypes.POINTER(wintypes.HANDLE),
			wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
		k32.CreateProcessW.argtypes = [wintypes.LPCWSTR, wintypes.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, wintypes.BOOL,
			wintypes.DWORD, ctypes.c_void_p, wintypes.LPCWSTR, ctypes.c_void_p, ctypes.c_void_p]
		k32.WaitForSingleObject.argtypes = [wintypes.HANDLE, wintypes.DWORD]
		k32.GetExitCodeProcess.argtypes = [wintypes.HANDLE, ctypes.POINTER(wintypes.DWORD)]
		k32.CloseHandle.argtypes = [wintypes.HANDLE]
		me = k32.GetCurrentProcess()
		inherit: list = []
		for n in (-10, -11, -12):  # stdin, stdout, stderr, passed on as inheritable copies
			h = k32.GetStdHandle(n)
			dup = wintypes.HANDLE()
			if h and k32.DuplicateHandle(me, h, me, ctypes.byref(dup), 0, True, 2):  # DUPLICATE_SAME_ACCESS
				inherit.append(dup)
			else:
				inherit.append(wintypes.HANDLE())
		si = StartupInfo()
		si.cb = ctypes.sizeof(si)
		si.lpDesktop = HIDDEN_DESKTOP
		si.dwFlags = 0x100  # STARTF_USESTDHANDLES
		si.hStdInput, si.hStdOutput, si.hStdError = inherit
		pi = ProcessInfo()
		line = ctypes.create_unicode_buffer(subprocess.list2cmdline(cmd))
		suspended = 0x4 if slot is not None else 0  # CREATE_SUSPENDED: into the queue's caps before it runs
		ok = k32.CreateProcessW(None, line, None, None, True, 0x08000000 | priority_class | suspended, None, cwd,
			ctypes.byref(si), ctypes.byref(pi))  # CREATE_NO_WINDOW
		for dup in inherit:
			if dup:
				k32.CloseHandle(dup)
		if not ok:
			raise OSError(ctypes.GetLastError(), f"CreateProcess failed: {cmd[0]}")
		if slot is not None:
			slot.adopt(process_handle=pi.hProcess)
			k32.ResumeThread.argtypes = [wintypes.HANDLE]
			k32.ResumeThread(pi.hThread)
		k32.CloseHandle(pi.hThread)
		self._handle = pi.hProcess
		self.pid = int(pi.dwProcessId)
		self.returncode: int | None = None

	def poll(self) -> int | None:
		return self.wait(0) if self.returncode is None else self.returncode

	def wait(self, timeout: float | None = None) -> int:
		if self.returncode is not None:
			return self.returncode
		import ctypes
		from ctypes import wintypes
		ms = 0xFFFFFFFF if timeout is None else int(timeout * 1000)
		# wait in short slices so Ctrl+C still gets through
		left = ms
		while True:
			r = self._k32.WaitForSingleObject(self._handle, min(left, 250) if ms != 0xFFFFFFFF else 250)
			if r == 0:
				break
			if ms != 0xFFFFFFFF:
				left -= 250
				if left <= 0:
					if timeout == 0:
						return None  # type: ignore[return-value]
					raise subprocess.TimeoutExpired("godot", timeout or 0)
		code = wintypes.DWORD()
		self._k32.GetExitCodeProcess(self._handle, ctypes.byref(code))
		self.returncode = int(code.value)
		return self.returncode


# -- priority ------------------------------------------------------------------

def _tree(root: int) -> list[int]:
	"""root and every process descended from it (Windows)."""
	import ctypes
	from ctypes import wintypes

	class Entry(ctypes.Structure):
		_fields_ = [("dwSize", wintypes.DWORD), ("cntUsage", wintypes.DWORD), ("th32ProcessID", wintypes.DWORD),
			("th32DefaultHeapID", ctypes.c_size_t), ("th32ModuleID", wintypes.DWORD), ("cntThreads", wintypes.DWORD),
			("th32ParentProcessID", wintypes.DWORD), ("pcPriClassBase", ctypes.c_long), ("dwFlags", wintypes.DWORD),
			("szExeFile", ctypes.c_char * 260)]

	k32 = ctypes.windll.kernel32
	k32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
	snap = k32.CreateToolhelp32Snapshot(0x2, 0)
	parents: dict[int, int] = {}
	e = Entry()
	e.dwSize = ctypes.sizeof(Entry)
	ok = k32.Process32First(snap, ctypes.byref(e))
	while ok:
		parents[e.th32ProcessID] = e.th32ParentProcessID
		ok = k32.Process32Next(snap, ctypes.byref(e))
	k32.CloseHandle(snap)
	tree = [root]
	grew = True
	while grew:
		grew = False
		for pid, parent in parents.items():
			if parent in tree and pid not in tree:
				tree.append(pid)
				grew = True
	return tree


def _hold_below_normal(proc) -> None:
	"""Godot raises its own process to above normal as it starts (and the _console.exe
	wrapper runs the game as a child process): keep the whole tree below normal."""
	import ctypes
	k32 = ctypes.windll.kernel32
	k32.OpenProcess.restype = ctypes.c_void_p
	k32.GetPriorityClass.argtypes = [ctypes.c_void_p]
	k32.SetPriorityClass.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
	k32.CloseHandle.argtypes = [ctypes.c_void_p]
	below = subprocess.BELOW_NORMAL_PRIORITY_CLASS
	while proc.poll() is None:
		for pid in _tree(proc.pid):
			h = k32.OpenProcess(0x0200 | 0x0400, False, pid)  # PROCESS_SET_INFORMATION | QUERY_INFORMATION
			if h:
				if k32.GetPriorityClass(h) != below:
					k32.SetPriorityClass(h, below)
				k32.CloseHandle(h)
		time.sleep(0.5)


def _kill_tree(proc, s: machine_queue.Slot | None = None) -> None:
	if s is not None and s.job() is not None:
		s.kill(proc)
	elif os.name == "nt":
		subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)
	else:
		proc.kill()


# -- the command ---------------------------------------------------------------

def absolutize(arg: str, cwd: Path) -> str:
	"""A relative output path, bare or as `--key=path`, made absolute against cwd.
	(A list of spans of time, `--pilot-aim=17.0-23.5/26.8-28.6`, has a slash and isn't one.)"""
	key, value = arg.split("=", 1) if arg.startswith("--") and "=" in arg else ("", arg)
	if not value or value.startswith("-") or re.fullmatch(r"[\d./-]+-[\d./-]+", value) or "://" in value or Path(value).is_absolute() or "," in value or ":" in value:
		return arg
	if (key and ("/" in value or "\\" in value)) or Path(value).suffix.lower() in OUTPUT_EXTS:
		path = str((cwd / value).resolve())
		return f"{key}={path}" if key else path
	return arg


def main() -> int:
	a, game = _parse_args()
	if a.list or not a.profile:
		for name, p in PROFILES.items():
			print(f"{name:6} {p['about']}")
		return 0
	prof = PROFILES[a.profile]
	godot = find_godot(a.godot)
	hidden = bool(prof.get("hidden"))
	cmd, project, offscreen_flag = _command(a, prof, godot, game)
	if a.dry_run:
		print(subprocess.list2cmdline(cmd) if os.name == "nt" else " ".join(cmd))
		return 0
	if not (REPO / "frontline_sim.gdextension").exists():
		# without it the game stops at a parse error and never quits, holding its turn
		print("launch.py: this checkout has no native extension (frontline_sim.gdextension): "
			"build it with `python tools/build_native.py`, then `--import`", file=sys.stderr)
		return 2
	if (a.do_import or not (REPO / ".godot").exists()) and not _import_checkout(godot):
		return 1
	_make_output_folders(cmd)

	low = (a.priority or prof.get("priority", "low")) == "low"
	kind = queue_kind(a)
	if a.timeout is None and kind:
		a.timeout = QUEUED_TIMEOUT_S  # a hung run would hold the machine's turn for ever
	elif a.timeout is not None and a.timeout <= 0:
		a.timeout = None
	label = f"launch.py {a.profile} " + " ".join(game)[:120]
	turn = machine_queue.slot(kind, label.strip(), low) if kind else contextlib.nullcontext()
	with turn as s:
		began = time.time()
		proc = _start(cmd, project, hidden and os.name == "nt" and not offscreen_flag, low, s)
		try:
			return proc.wait(timeout=a.timeout)
		except subprocess.TimeoutExpired:
			_kill_tree(proc, s)
			print(f"launch.py: stopped after {a.timeout:g} s", file=sys.stderr)
			return 124
		except KeyboardInterrupt:
			_kill_tree(proc, s)
			return 130
		finally:
			if hidden and not a.keep:
				takes.after_run(cmd, began)


def _make_output_folders(cmd: list[str]) -> None:
	"""Godot won't write a screenshot or movie into a folder that isn't there (and the game
	still says it saved it): make the folders of the run's output files."""
	for arg in cmd:
		value = arg.split("=", 1)[1] if arg.startswith("--") and "=" in arg else arg
		path = Path(value)
		if path.is_absolute() and path.suffix.lower() in OUTPUT_EXTS:
			try:
				path.parent.mkdir(parents=True, exist_ok=True)
			except OSError:
				pass


def queue_kind(a: argparse.Namespace) -> str | None:
	"""Which machine-wide queue a run waits in (None: not queued)."""
	if a.no_queue or a.profile == "live":
		return None
	return "sim" if a.profile == "sim" else "render"


def _parse_args() -> tuple[argparse.Namespace, list[str]]:
	"""This script's options, and the game's own after a "--"."""
	argv = sys.argv[1:]
	game: list[str] = []
	if "--" in argv:
		i = argv.index("--")
		argv, game = argv[:i], argv[i + 1:]
	ap = argparse.ArgumentParser(prog="launch.py", usage="python tools/launch.py PROFILE [options] [-- GAME ARGS...]",
		description="Launch the game for a test, using as little of the machine as that kind of test needs. "
		"See the top of tools/launch.py.")
	ap.add_argument("profile", nargs="?", choices=sorted(PROFILES))
	ap.add_argument("--list", action="store_true", help="list the profiles")
	ap.add_argument("--godot")
	ap.add_argument("--res")
	ap.add_argument("--preset")
	ap.add_argument("--max-fps", type=int)
	ap.add_argument("--scene")
	ap.add_argument("--script")
	ap.add_argument("--engine", action="append", default=[])
	ap.add_argument("--priority", choices=["low", "normal"])
	ap.add_argument("--import", dest="do_import", action="store_true")
	ap.add_argument("--setting", action="append", default=[])
	ap.add_argument("--timeout", type=float)
	ap.add_argument("--window", choices=["hidden", "minimized"], default="hidden")
	ap.add_argument("--keep", action="store_true")
	ap.add_argument("--dry-run", action="store_true")
	ap.add_argument("--no-queue", action="store_true")
	a = ap.parse_args(argv)
	return a, game


def _import_checkout(godot: str) -> bool:
	"""Imports the checkout's assets; False (the errors printed) if a script doesn't parse."""
	print("importing the checkout ...", flush=True)
	r = machine_queue.run([godot, "--headless", "--path", str(REPO), "--import"], "build", f"import {REPO.name}",
		capture_output=True, text=True)
	bad = [ln for ln in (r.stdout + r.stderr).splitlines() if "SCRIPT ERROR" in ln or "Parse Error" in ln]
	if bad:
		print("\n".join(bad), file=sys.stderr)
		return False
	return True


def _command(a: argparse.Namespace, prof: dict, godot: str, game: list[str]) -> tuple[list[str], Path, bool]:
	"""The command line for a profile; the project to run in (a shadow of the checkout
	when the profile overrides settings); whether the game draws offscreen."""
	hidden = bool(prof.get("hidden"))
	res = a.res or prof.get("res")
	w, h = (int(v) for v in (res or "1280x720").lower().split("x"))
	prefix: list[str] = []
	engine: list[str] = []
	override = prof.get("override", "")
	offscreen_flag = False
	minimized = hidden and a.window == "minimized"
	if hidden and not minimized and os.name != "nt":
		if sys.platform == "darwin":
			engine += mac_hidden.args(f"{w}x{h}")
		elif shutil.which("xvfb-run"):
			prefix = ["xvfb-run", "-a", "-s", f"-screen 0 {w}x{h}x24"]
		else:
			minimized = True
	if minimized:
		override, offscreen_flag = MINIMIZED_OVERRIDE + "\n" + override, True
	extra = settings_override(getattr(a, "setting", []))
	if extra:
		override = (override + "\n" + extra) if override else extra
	project = shadow(override) if override else REPO

	cwd = Path.cwd()
	cmd = [*prefix, godot, *prof["engine"], *engine]
	if res and "--headless" not in prof["engine"]:
		cmd += ["--resolution", f"{w}x{h}"]
	max_fps = a.max_fps if a.max_fps is not None else (60 if hidden else None)
	if max_fps is not None:
		cmd += ["--max-fps", str(max_fps)]
	cmd += [absolutize(e, cwd) for e in a.engine]
	cmd += ["--path", str(project)]
	if a.script:
		cmd += ["--script", a.script]
	elif a.scene:
		cmd.append(a.scene)
	defaults = list(prof["game"])
	preset = a.preset or prof.get("preset")
	if preset:
		defaults.append(f"--preset={preset}")
	if offscreen_flag:
		defaults.append("--offscreen")
	# the profile's settings first: the game's switches are last-wins, so the caller's own win
	cmd += ["--", *defaults, *[absolutize(g, cwd) for g in game]]
	return cmd, project, offscreen_flag


def _start(cmd: list[str], project: Path, on_hidden_desktop: bool, low: bool,
		s: machine_queue.Slot | None = None) -> subprocess.Popen | DesktopProcess:
	"""Starts the game: on a hidden Windows desktop when asked, below normal priority when low,
	inside the machine-wide queue's caps when it has a turn."""
	proc: subprocess.Popen | DesktopProcess
	if on_hidden_desktop:
		if s is not None:
			os.environ["FL_QUEUE_HELD"] = s.env()["FL_QUEUE_HELD"]  # (the game inherits this process's environment)
		proc = DesktopProcess(cmd, str(project), subprocess.BELOW_NORMAL_PRIORITY_CLASS if low else 0, s)
	elif s is not None:
		proc = s.popen(cmd, cwd=str(project))
	else:
		kw: dict = {}
		if low and os.name == "nt":
			kw["creationflags"] = subprocess.BELOW_NORMAL_PRIORITY_CLASS
		elif low:
			kw["preexec_fn"] = lambda: os.nice(10)
		proc = subprocess.Popen(cmd, cwd=str(project), **kw)
	if low and os.name == "nt":
		threading.Thread(target=_hold_below_normal, args=(proc,), daemon=True).start()
	return proc


if __name__ == "__main__":
	sys.exit(main())
