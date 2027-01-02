"""A machine-wide queue for heavy jobs (renders, recordings, encodes, imports,
headless sims), so that several sessions working on one computer at once take
turns instead of piling onto it, and every job is kept to a share of it.

    python tools/machine_queue.py status
    python tools/machine_queue.py run KIND [--label TEXT] -- COMMAND ARGS...

    from machine_queue import run, slot
    run([ffmpeg, ...], "encode", label="hero clip", check=True)   # like subprocess.run
    with slot("render", "beachhead take") as s:                    # several steps in one turn
        proc = s.popen([godot, ...])

What a job gets:

- **A turn.** Each kind of job has a few slots on the machine (render 1, encode 1,
  build 1, sim 2). A job waits for a free one, first come first served across all
  kinds (the job that has waited longest and has a slot free goes next), printing
  "queued behind <who>" while it waits. The slots are lock files in the system
  temp folder that the operating system unlocks when the holder exits, however
  it exits, so a crashed or killed job never leaves the queue stuck.
- **Room to run.** Before it starts, a job also waits until the machine has
  enough free memory (and free video memory for renders, from nvidia-smi), and
  until the CPU caps of the jobs already running, with its own, come to no more
  than 80 % of the machine (a render and an encode together, say, but not a
  render and a build): the rest stays free for whoever is using the computer.
- **A share, on Windows.** The job runs in a job object: below-normal priority
  that the game can't raise, a hard cap on how much of the CPU it may use, a cap
  on the memory it may commit, and the whole process tree is killed when the
  job's owner goes away, so no game is left running for days.
  Elsewhere it runs at nice 10 with no caps (on Linux it, though not its own
  children, dies with its owner).

A job started from inside another job's turn (FL_QUEUE_HELD names the kinds held
by a parent) doesn't queue again for the same kind: a recorder that holds the
render slot can start the game through tools/launch.py.

Settings (environment):
    FL_QUEUE=off                     no queue, no caps (CI, timing runs)
    FL_QUEUE_<KIND>_SLOTS=N          slots of that kind (FL_QUEUE_RENDER_SLOTS=2)
    FL_QUEUE_<KIND>_CPU=PERCENT      CPU cap of one job, % of the whole machine (0: none)
    FL_QUEUE_<KIND>_MEM_GB=N         commit cap of one job in GB (0: none)
    FL_QUEUE_<KIND>_FREE_GB=N        free RAM needed before it starts
    FL_QUEUE_TOTAL_CPU=PERCENT       what all running jobs' CPU caps may add up to (80)
    FL_QUEUE_MEM_WAIT=SECONDS        how long to wait for memory before giving up (900)
    FL_QUEUE_DIR=PATH                where the slot files live (the system temp folder)
"""

from __future__ import annotations

import argparse
import contextlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Iterator

# per kind: slots on the machine, CPU cap of one job (% of all cores), commit cap
# of one job (share of physical RAM), free RAM and free video memory (GB) it waits for
KINDS: dict[str, dict] = {
	"render": {"slots": 1, "cpu": 50, "mem": 0.40, "free_gb": 6.0, "free_vram_gb": 4.0,
		"about": "anything that draws: screenshots, recordings, rendered benchmarks"},
	"encode": {"slots": 1, "cpu": 30, "mem": 0.15, "free_gb": 3.0, "free_vram_gb": 0.0,
		"about": "ffmpeg / Media Foundation encodes and cuts"},
	"build": {"slots": 1, "cpu": 40, "mem": 0.30, "free_gb": 4.0, "free_vram_gb": 0.0,
		"about": "Godot imports, native builds, exports"},
	"sim": {"slots": 2, "cpu": 15, "mem": 0.15, "free_gb": 3.0, "free_vram_gb": 0.0,
		"about": "headless game runs: scenarios, AI battles, tests"},
}

GB = 1024 ** 3
POLL_S = 2.0
EX_TEMPFAIL = 75


def enabled() -> bool:
	return os.environ.get("FL_QUEUE", "").lower() not in ("off", "0", "no", "false")


def setting(kind: str, key: str) -> float:
	raw = os.environ.get(f"FL_QUEUE_{kind.upper()}_{key.upper()}")
	if raw:
		try:
			return float(raw)
		except ValueError:
			pass
	base = KINDS[kind]
	if key == "mem_gb":
		total = total_ram()
		return round(base["mem"] * total / GB, 1) if total else 0.0
	return float(base[key])


def queue_dir() -> Path:
	d = Path(os.environ.get("FL_QUEUE_DIR") or Path(tempfile.gettempdir()) / "frontline-machine-queue")
	d.mkdir(parents=True, exist_ok=True)
	return d


# -- processes -------------------------------------------------------------------

def alive(pid: int) -> bool:
	if pid <= 0:
		return False
	if os.name == "nt":
		import ctypes
		k32 = ctypes.windll.kernel32
		k32.OpenProcess.restype = ctypes.c_void_p
		h = k32.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
		if not h:
			return False
		code = ctypes.c_ulong()
		k32.GetExitCodeProcess(ctypes.c_void_p(h), ctypes.byref(code))
		k32.CloseHandle(ctypes.c_void_p(h))
		return code.value == 259  # STILL_ACTIVE
	try:
		os.kill(pid, 0)
	except ProcessLookupError:
		return False
	except PermissionError:
		return True
	return True


# -- memory ----------------------------------------------------------------------

def _win_memory() -> tuple[int, int]:
	import ctypes
	from ctypes import wintypes

	class Status(ctypes.Structure):
		_fields_ = [("dwLength", wintypes.DWORD), ("dwMemoryLoad", wintypes.DWORD), ("ullTotalPhys", ctypes.c_uint64),
			("ullAvailPhys", ctypes.c_uint64), ("ullTotalPageFile", ctypes.c_uint64), ("ullAvailPageFile", ctypes.c_uint64),
			("ullTotalVirtual", ctypes.c_uint64), ("ullAvailVirtual", ctypes.c_uint64), ("ullAvailExtendedVirtual", ctypes.c_uint64)]

	s = Status()
	s.dwLength = ctypes.sizeof(Status)
	ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(s))
	# free RAM, and what can still be committed (ullAvailPageFile is the commit limit left:
	# RAM + page file): Windows stalls when either runs out
	return int(s.ullAvailPhys), int(s.ullAvailPageFile)


def total_ram() -> int:
	if os.name == "nt":
		import ctypes
		from ctypes import wintypes

		class Status(ctypes.Structure):
			_fields_ = [("dwLength", wintypes.DWORD), ("dwMemoryLoad", wintypes.DWORD), ("ullTotalPhys", ctypes.c_uint64),
				("rest", ctypes.c_uint64 * 6)]

		s = Status()
		s.dwLength = ctypes.sizeof(Status)
		ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(s))
		return int(s.ullTotalPhys)
	try:
		return os.sysconf("SC_PAGE_SIZE") * os.sysconf("SC_PHYS_PAGES")
	except (ValueError, OSError, AttributeError):
		return 0


def free_ram() -> int | None:
	"""Bytes of memory a new job could have without the machine swapping (None: unknown)."""
	if os.name == "nt":
		avail, commit_left = _win_memory()
		return min(avail, commit_left)
	try:
		with open("/proc/meminfo") as f:
			for line in f:
				if line.startswith("MemAvailable:"):
					return int(line.split()[1]) * 1024
	except OSError:
		pass
	if sys.platform == "darwin":
		try:
			out = subprocess.run(["vm_stat"], capture_output=True, text=True, timeout=5).stdout
			page = 16384 if "16384" in out.splitlines()[0] else 4096
			pages = 0
			for line in out.splitlines():
				if line.startswith(("Pages free", "Pages inactive", "Pages speculative", "Pages purgeable")):
					pages += int(line.split(":")[1].strip().rstrip("."))
			return pages * page
		except (OSError, ValueError, IndexError, subprocess.SubprocessError):
			return None
	return None


def free_vram() -> int | None:
	"""Free video memory on the emptiest NVIDIA card (None: no nvidia-smi)."""
	smi = shutil.which("nvidia-smi")
	if not smi:
		return None
	try:
		out = subprocess.run([smi, "--query-gpu=memory.free", "--format=csv,noheader,nounits"], capture_output=True,
			text=True, timeout=10).stdout
		values = [int(v) for v in out.split() if v.strip().isdigit()]
	except (OSError, subprocess.SubprocessError):
		return None
	return max(values) * 1024 * 1024 if values else None


def total_cpu() -> float:
	try:
		return float(os.environ.get("FL_QUEUE_TOTAL_CPU", "80"))
	except ValueError:
		return 80.0


def cpu_in_use() -> tuple[float, list[dict]]:
	"""The CPU caps of the jobs running now, added up, and the jobs."""
	busy = [h for kind in KINDS for h in holders(kind)]
	return sum(float(h.get("cpu", 0)) for h in busy), busy


def cpu_short(mine: float, me: dict | None = None) -> str:
	"""Why a job capped at `mine` % can't start yet for want of CPU ('' when it can): the
	running jobs' caps and its own would pass the machine's total, or a job of another
	kind has waited longer and could have the next turn (so nobody is overtaken: a
	stream of renders can't starve the builds)."""
	if mine <= 0:
		return ""
	used, busy = cpu_in_use()
	if busy and used + mine > total_cpu():
		who = ", ".join(f"{h.get('label', 'a job')} ({float(h.get('cpu', 0)):.0f} %)" for h in busy)
		return f"{used:.0f} % of the CPU is taken by {who}; all jobs together get {total_cpu():.0f} % at most"
	if me is not None:
		for kind in KINDS:
			if kind == me.get("kind"):
				continue
			# (told from the queue's files, not from what the older job says of itself: it only
			# looks every POLL_S, and this one may look first when a slot comes free)
			turns = max(1, int(setting(kind, "slots"))) - len(holders(kind))
			for w in waiters(kind)[:max(0, turns)]:
				if w.get("no_room") and not busy:
					continue  # no job here holds the memory it wants, so its turn may be long in coming
				if (w["since"], w["pid"]) < (me["since"], me["pid"]):
					return f"{w.get('label', 'a job')} has been waiting longer"
	return ""


def room_for(kind: str) -> str:
	"""Why the machine hasn't the memory for a job of this kind now ('' when it has)."""
	need = setting(kind, "free_gb") * GB
	have = free_ram()
	if need and have is not None and have < need:
		return f"{have / GB:.1f} GB of memory free, {need / GB:.0f} GB wanted"
	need_v = setting(kind, "free_vram_gb") * GB
	if need_v:
		have_v = free_vram()
		if have_v is not None and have_v < need_v:
			return f"{have_v / GB:.1f} GB of video memory free, {need_v / GB:.0f} GB wanted"
	return ""


# -- locks -------------------------------------------------------------------------

class _FileLock:
	"""An exclusive lock on a file that the operating system drops when the process ends."""

	def __init__(self, path: Path) -> None:
		self.path = path
		self.fd: int | None = None

	def try_acquire(self) -> bool:
		fd = os.open(self.path, os.O_RDWR | os.O_CREAT, 0o666)
		try:
			if os.name == "nt":
				import msvcrt
				os.lseek(fd, 0, os.SEEK_SET)
				msvcrt.locking(fd, msvcrt.LK_NBLCK, 1)
			else:
				import fcntl
				fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
		except OSError:
			os.close(fd)
			return False
		self.fd = fd
		return True

	def release(self) -> None:
		if self.fd is None:
			return
		try:
			if os.name == "nt":
				import msvcrt
				os.lseek(self.fd, 0, os.SEEK_SET)
				msvcrt.locking(self.fd, msvcrt.LK_UNLCK, 1)
			else:
				import fcntl
				fcntl.flock(self.fd, fcntl.LOCK_UN)
		finally:
			os.close(self.fd)
			self.fd = None


def _read_json(p: Path) -> dict:
	try:
		return json.loads(p.read_text(encoding="utf-8"))
	except (OSError, ValueError):
		return {}


def _write_json(p: Path, data: dict) -> None:
	tmp = p.with_name(f"{p.name}.{os.getpid()}.tmp")
	tmp.write_text(json.dumps(data), encoding="utf-8")
	os.replace(tmp, p)


def holders(kind: str) -> list[dict]:
	"""Who holds the slots of this kind now."""
	d = queue_dir()
	out = []
	for i in range(max(1, int(setting(kind, "slots")))):
		info = _read_json(d / f"{kind}-{i}.json")
		if info and alive(int(info.get("pid", 0))) and _locked(d / f"{kind}-{i}.lock"):
			out.append(info)
	return out


def _locked(path: Path) -> bool:
	probe = _FileLock(path)
	if probe.try_acquire():
		probe.release()
		return False
	return True


def waiters(kind: str) -> list[dict]:
	"""Jobs waiting for this kind, oldest first (stale entries cleared)."""
	out = []
	for p in queue_dir().glob(f"wait-{kind}-*.json"):
		info = _read_json(p)
		if info and alive(int(info.get("pid", 0))):
			out.append(info)
		else:
			with contextlib.suppress(OSError):
				p.unlink()
	return sorted(out, key=lambda w: (w.get("since", 0), w.get("pid", 0)))


def _describe(info: dict) -> str:
	mins = (time.time() - float(info.get("since", time.time()))) / 60
	return f"{info.get('label') or 'a job'} (pid {info.get('pid')}, {mins:.0f} min, in {info.get('cwd', '?')})"


# -- the job object (Windows) ----------------------------------------------------

class _WinJob:
	"""A Windows job object: below-normal priority it can't leave, a CPU cap, a commit
	cap, and everything in it killed when the last handle (ours) closes."""

	def __init__(self, cpu_percent: float, mem_bytes: int, low: bool) -> None:
		import ctypes
		from ctypes import wintypes
		self._ct = ctypes
		k32 = self._k32 = ctypes.windll.kernel32
		k32.CreateJobObjectW.restype = wintypes.HANDLE
		k32.AssignProcessToJobObject.argtypes = [wintypes.HANDLE, wintypes.HANDLE]
		k32.SetInformationJobObject.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
		k32.TerminateJobObject.argtypes = [wintypes.HANDLE, wintypes.UINT]
		k32.CloseHandle.argtypes = [wintypes.HANDLE]
		k32.OpenProcess.restype = wintypes.HANDLE

		class Basic(ctypes.Structure):
			_fields_ = [("PerProcessUserTimeLimit", ctypes.c_int64), ("PerJobUserTimeLimit", ctypes.c_int64),
				("LimitFlags", wintypes.DWORD), ("MinimumWorkingSetSize", ctypes.c_size_t),
				("MaximumWorkingSetSize", ctypes.c_size_t), ("ActiveProcessLimit", wintypes.DWORD),
				("Affinity", ctypes.c_size_t), ("PriorityClass", wintypes.DWORD), ("SchedulingClass", wintypes.DWORD)]

		class Extended(ctypes.Structure):
			_fields_ = [("Basic", Basic), ("IoInfo", ctypes.c_uint64 * 6), ("ProcessMemoryLimit", ctypes.c_size_t),
				("JobMemoryLimit", ctypes.c_size_t), ("PeakProcessMemoryUsed", ctypes.c_size_t),
				("PeakJobMemoryUsed", ctypes.c_size_t)]

		class CpuRate(ctypes.Structure):
			_fields_ = [("ControlFlags", wintypes.DWORD), ("CpuRate", wintypes.DWORD)]

		self.handle = k32.CreateJobObjectW(None, None)
		if not self.handle:
			raise OSError(ctypes.GetLastError(), "CreateJobObject failed")
		ext = Extended()
		flags = 0x2000  # KILL_ON_JOB_CLOSE
		if low:
			flags |= 0x20  # PRIORITY_CLASS
			ext.Basic.PriorityClass = subprocess.BELOW_NORMAL_PRIORITY_CLASS
		if mem_bytes > 0:
			flags |= 0x200  # JOB_MEMORY
			ext.JobMemoryLimit = mem_bytes
		ext.Basic.LimitFlags = flags
		if not k32.SetInformationJobObject(self.handle, 9, ctypes.byref(ext), ctypes.sizeof(ext)):
			raise OSError(ctypes.GetLastError(), "SetInformationJobObject (limits) failed")
		if cpu_percent > 0:
			rate = CpuRate(0x1 | 0x4, int(min(cpu_percent, 100) * 100))  # ENABLE | HARD_CAP, in 1/100 %
			if not k32.SetInformationJobObject(self.handle, 15, ctypes.byref(rate), ctypes.sizeof(rate)):
				print(f"machine_queue: couldn't cap the CPU ({ctypes.GetLastError()})", file=sys.stderr)

	def add_handle(self, process_handle: int) -> None:
		if not self._k32.AssignProcessToJobObject(self.handle, process_handle):
			raise OSError(self._ct.GetLastError(), "AssignProcessToJobObject failed")

	def add_pid(self, pid: int) -> None:
		h = self._k32.OpenProcess(0x0001 | 0x0100, False, pid)  # PROCESS_TERMINATE | PROCESS_SET_QUOTA
		if not h:
			raise OSError(self._ct.GetLastError(), f"OpenProcess {pid} failed")
		try:
			self.add_handle(h)
		finally:
			self._k32.CloseHandle(h)

	def terminate(self, code: int = 1) -> None:
		self._k32.TerminateJobObject(self.handle, code)

	def close(self) -> None:
		if self.handle:
			self._k32.CloseHandle(self.handle)  # (kills whatever is still in it)
			self.handle = None


def _posix_child(low: bool) -> None:
	"""In the child, before it runs: nice 10, and on Linux die with the job's owner
	(as a Windows job object's processes do)."""
	if low:
		os.nice(10)
	if sys.platform.startswith("linux"):
		with contextlib.suppress(OSError, AttributeError):
			import ctypes
			import signal
			ctypes.CDLL(None).prctl(1, int(signal.SIGKILL))  # PR_SET_PDEATHSIG


def _resume(proc: subprocess.Popen) -> None:
	import ctypes
	ntdll = ctypes.windll.ntdll
	ntdll.NtResumeProcess.argtypes = [ctypes.c_void_p]
	ntdll.NtResumeProcess(ctypes.c_void_p(int(proc._handle)))  # type: ignore[attr-defined]


# -- a turn ------------------------------------------------------------------------

class Slot:
	"""A job's turn on the machine. Start its processes with popen() (or adopt() one
	started otherwise) so that they run inside its caps."""

	def __init__(self, kind: str, label: str, low: bool = True, caps: bool = True) -> None:
		if kind not in KINDS:
			raise ValueError(f"unknown job kind {kind!r} (one of {', '.join(KINDS)})")
		self.kind = kind
		self.label = label
		self.low = low
		self.caps = caps and enabled()
		self.nested = kind in os.environ.get("FL_QUEUE_HELD", "").split(",")
		self._lock: _FileLock | None = None
		self._job: _WinJob | None = None
		self._wait_file: Path | None = None

	# taking and giving back the turn
	def acquire(self) -> None:
		if not enabled() or self.nested:
			return
		d = queue_dir()
		cpu = setting(self.kind, "cpu") if self.low and self.caps else 0.0
		me = {"pid": os.getpid(), "label": self.label, "cwd": os.getcwd(), "since": time.time(), "kind": self.kind,
			"cpu": cpu, "cpu_blocked": cpu > 0}
		self._wait_file = d / f"wait-{self.kind}-{os.getpid()}-{id(self)}.json"
		_write_json(self._wait_file, me)
		said = ""
		said_at = 0.0
		mem_wait_since: float | None = None
		mem_wait_limit = float(os.environ.get("FL_QUEUE_MEM_WAIT", "900"))
		try:
			while True:
				ahead = [w for w in waiters(self.kind) if (w["since"], w["pid"]) < (me["since"], me["pid"])]
				slots = max(1, int(setting(self.kind, "slots")))
				if len(ahead) < slots - len(holders(self.kind)):
					short = room_for(self.kind)
					busy_cpu = "" if short else cpu_short(cpu, me)
					if bool(short) != bool(me.get("no_room")):
						# (cpu_blocked is for jobs from checkouts older than no_room: they give way to
						# an older job only while it says this)
						me["no_room"] = bool(short)
						me["cpu_blocked"] = cpu > 0 and not short
						_write_json(self._wait_file, me)
					if busy_cpu:
						mem_wait_since = None
						msg = f"{self.label}: waiting for CPU: {busy_cpu}"
					elif short:
						mem_wait_since = mem_wait_since or time.time()
						if time.time() - mem_wait_since > mem_wait_limit:
							raise SystemExit(f"machine_queue: gave up after {mem_wait_limit:.0f} s waiting for room: {short}")
						msg = f"{self.label}: waiting for room: {short}"
					else:
						mem_wait_since = None
						for i in range(slots):
							lock = _FileLock(d / f"{self.kind}-{i}.lock")
							if lock.try_acquire():
								self._lock = lock
								_write_json(d / f"{self.kind}-{i}.json", {**me, "since": time.time()})
								if said:
									print(f"machine_queue: {self.kind} slot free, starting {self.label}", file=sys.stderr, flush=True)
								return
						msg = ""
				else:
					msg = ""
				if not msg:
					busy = holders(self.kind)
					who = "; ".join(_describe(h) for h in busy) or "a job that's starting"
					msg = f"{self.label}: queued for the {self.kind} slot behind {who}"
					if ahead:
						msg += f" ({len(ahead)} waiting ahead)"
				if msg != said or time.time() - said_at > 60:
					print(f"machine_queue: {msg}", file=sys.stderr, flush=True)
					said, said_at = msg, time.time()
				time.sleep(POLL_S)
		finally:
			if self._wait_file:
				with contextlib.suppress(OSError):
					self._wait_file.unlink()

	def release(self) -> None:
		if self._job:
			self._job.close()
			self._job = None
		if self._lock:
			self._lock.release()
			self._lock = None

	def __enter__(self) -> Slot:
		self.acquire()
		return self

	def __exit__(self, *exc: object) -> None:
		self.release()

	# the processes of the job
	def env(self, base: dict | None = None) -> dict:
		env = dict(os.environ if base is None else base)
		held = [k for k in env.get("FL_QUEUE_HELD", "").split(",") if k]
		if self.kind not in held:
			held.append(self.kind)
		env["FL_QUEUE_HELD"] = ",".join(held)
		return env

	def job(self) -> _WinJob | None:
		"""This turn's job object (Windows, caps on), made on first use."""
		if os.name != "nt" or not self.caps or self.nested:
			return None
		if self._job is None:
			cpu = setting(self.kind, "cpu") if self.low else 0.0
			mem = int(setting(self.kind, "mem_gb") * GB)
			try:
				self._job = _WinJob(cpu, mem, self.low)
			except OSError as e:
				print(f"machine_queue: no job object ({e}); running uncapped", file=sys.stderr)
				self.caps = False
				return None
		return self._job

	def popen(self, cmd: list[str], **kw: object) -> subprocess.Popen:
		"""subprocess.Popen, inside this turn's caps."""
		kw["env"] = self.env(kw.get("env"))  # type: ignore[arg-type]
		job = self.job()
		if os.name == "nt":
			flags = int(kw.pop("creationflags", 0) or 0)
			if self.low:
				flags |= subprocess.BELOW_NORMAL_PRIORITY_CLASS
			if job:
				flags |= 0x4  # CREATE_SUSPENDED: in the job before it runs a line (or starts a child)
			proc = subprocess.Popen(cmd, creationflags=flags, **kw)  # type: ignore[arg-type]
			if job:
				try:
					job.add_handle(int(proc._handle))  # type: ignore[attr-defined]
				except OSError as e:
					print(f"machine_queue: {e}; running uncapped", file=sys.stderr)
				_resume(proc)
			return proc
		if "preexec_fn" not in kw:
			low = self.low
			kw["preexec_fn"] = lambda: _posix_child(low)
		return subprocess.Popen(cmd, **kw)  # type: ignore[arg-type]

	def adopt(self, process_handle: int | None = None, pid: int | None = None) -> None:
		"""Put a process started some other way (still suspended, ideally) into the caps."""
		job = self.job()
		if not job:
			return
		try:
			if process_handle is not None:
				job.add_handle(process_handle)
			elif pid is not None:
				job.add_pid(pid)
		except OSError as e:
			print(f"machine_queue: {e}; running uncapped", file=sys.stderr)

	def kill(self, proc: subprocess.Popen | None = None) -> None:
		"""Stops the job's whole process tree."""
		if self._job:
			self._job.terminate()
		elif proc is not None:
			if os.name == "nt":
				subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)], capture_output=True)
			else:
				proc.kill()


@contextlib.contextmanager
def slot(kind: str, label: str = "", low: bool = True, caps: bool = True) -> Iterator[Slot]:
	s = Slot(kind, label or _default_label(), low, caps)
	with s:
		yield s


def _default_label() -> str:
	return Path(sys.argv[0]).name if sys.argv and sys.argv[0] else "a job"


def run(cmd: list[str], kind: str, label: str = "", *, input: str | bytes | None = None,
		timeout: float | None = None, check: bool = False, capture_output: bool = False,
		low: bool = True, **kw: object) -> subprocess.CompletedProcess:
	"""subprocess.run, after waiting for a turn of this kind and inside its caps."""
	if capture_output:
		kw["stdout"] = kw["stderr"] = subprocess.PIPE
	if input is not None:
		kw["stdin"] = subprocess.PIPE
	with slot(kind, label or Path(str(cmd[0])).name, low) as s:
		proc = s.popen(cmd, **kw)
		try:
			out, err = proc.communicate(input, timeout=timeout)
		except subprocess.TimeoutExpired:
			s.kill(proc)
			proc.communicate()
			raise
		except BaseException:
			s.kill(proc)
			raise
	result = subprocess.CompletedProcess(cmd, proc.returncode, out, err)
	if check:
		result.check_returncode()
	return result


# -- the command line ------------------------------------------------------------

def status() -> str:
	lines = []
	if not enabled():
		lines.append("FL_QUEUE=off: the queue is switched off in this shell")
	free = free_ram()
	vram = free_vram()
	lines.append(f"free memory {free / GB:.1f} GB" if free is not None else "free memory unknown")
	if vram is not None:
		lines.append(f"free video memory {vram / GB:.1f} GB")
	for kind in KINDS:
		busy = holders(kind)
		waiting = waiters(kind)
		slots = max(1, int(setting(kind, "slots")))
		cap = f"cpu {setting(kind, 'cpu'):.0f}%, memory {setting(kind, 'mem_gb'):.0f} GB"
		lines.append(f"{kind}: {len(busy)}/{slots} busy, {len(waiting)} waiting ({cap})")
		lines += [f"  running  {_describe(h)}" for h in busy]
		lines += [f"  waiting  {_describe(w)}" for w in waiting]
	return "\n".join(lines)


def main(argv: list[str] | None = None) -> int:
	argv = list(sys.argv[1:] if argv is None else argv)
	cmd: list[str] = []
	if "--" in argv:
		i = argv.index("--")
		argv, cmd = argv[:i], argv[i + 1:]
	ap = argparse.ArgumentParser(prog="machine_queue.py", description="A machine-wide queue for heavy jobs. "
		"See the top of tools/machine_queue.py.")
	sub = ap.add_subparsers(dest="what", required=True)
	sub.add_parser("status", help="who holds and who waits for each kind of slot")
	r = sub.add_parser("run", help="run a command in its turn: run KIND [--label TEXT] -- COMMAND ...")
	r.add_argument("kind", choices=sorted(KINDS))
	r.add_argument("--label", default="")
	r.add_argument("--priority", choices=["low", "normal"], default="low")
	a = ap.parse_args(argv)
	if a.what == "status":
		print(status())
		return 0
	if not cmd:
		ap.error("run wants a command after --")
	try:
		return run(cmd, a.kind, a.label or " ".join(Path(cmd[0]).name.split()), low=a.priority == "low").returncode
	except KeyboardInterrupt:
		return 130


if __name__ == "__main__":
	sys.exit(main())
