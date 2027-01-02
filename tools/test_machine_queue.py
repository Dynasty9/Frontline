"""Checks for tools/machine_queue.py: python -m unittest discover -s tools -p test_machine_queue.py"""
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest.mock import patch

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import machine_queue  # noqa: E402

QUEUE = str(HERE / "machine_queue.py")


def started_at(out: str, mark: str) -> float:
	for line in out.splitlines():
		if line.startswith(mark):
			return float(line.split()[1])
	raise AssertionError(f"{mark} never started:\n{out}")


class QueueTest(unittest.TestCase):
	def setUp(self) -> None:
		self.dir = tempfile.TemporaryDirectory()
		self.env = {**os.environ, "FL_QUEUE_DIR": self.dir.name, "FL_QUEUE_RENDER_FREE_GB": "0",
			"FL_QUEUE_RENDER_FREE_VRAM_GB": "0", "FL_QUEUE_SIM_FREE_GB": "0"}
		self.env.pop("FL_QUEUE_HELD", None)
		self.env.pop("FL_QUEUE", None)

	def tearDown(self) -> None:
		self.dir.cleanup()

	def job(self, kind: str, mark: str, seconds: float, extra: dict | None = None) -> subprocess.Popen:
		code = f"import time; print('{mark}', time.time(), flush=True); time.sleep({seconds})"
		return subprocess.Popen([sys.executable, QUEUE, "run", kind, "--label", mark, "--", sys.executable, "-c", code],
			env={**self.env, **(extra or {})}, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

	def test_render_jobs_take_turns_in_order(self):
		jobs = []
		for i in range(3):
			jobs.append(self.job("render", f"job{i}", 1.0))
			time.sleep(0.4)
		outs = [j.communicate(timeout=60) for j in jobs]
		starts = [started_at(o, f"job{i}") for i, (o, _) in enumerate(outs)]
		self.assertLess(starts[0], starts[1])
		self.assertLess(starts[1], starts[2])
		self.assertGreaterEqual(starts[1] - starts[0], 0.9)
		self.assertGreaterEqual(starts[2] - starts[1], 0.9)
		self.assertIn("queued for the render slot behind job0", outs[1][1])

	def test_two_sims_run_at_once(self):
		a = self.job("sim", "a", 1.5)
		time.sleep(0.3)
		b = self.job("sim", "b", 0.1)
		out_a, out_b = a.communicate(timeout=60)[0], b.communicate(timeout=60)[0]
		self.assertLess(started_at(out_b, "b") - started_at(out_a, "a"), 1.2)

	def test_a_killed_holder_frees_its_slot(self):
		holder = self.job("render", "holder", 60)
		time.sleep(1.0)
		holder.kill()
		holder.communicate()
		nxt = self.job("render", "next", 0)
		out, err = nxt.communicate(timeout=30)
		self.assertIn("next", out, err)

	def test_a_job_inside_a_turn_does_not_queue_again(self):
		nested = self.job("render", "inner", 0, {"FL_QUEUE_HELD": "render"})
		holder = self.job("render", "outer", 5)
		try:
			out, err = nested.communicate(timeout=4)
			self.assertIn("inner", out, err)
		finally:
			holder.kill()
			holder.communicate()

	def test_jobs_together_keep_to_the_machines_cpu_budget(self):
		extra = {"FL_QUEUE_BUILD_FREE_GB": "0"}
		render = self.job("render", "render", 2.0)
		time.sleep(0.6)
		build = self.job("build", "build", 0, extra)  # 50 + 40 > 80: waits for the render
		time.sleep(0.3)
		sim = self.job("sim", "sim", 0)  # but a build is waiting longer: the sim waits behind it
		out_r = render.communicate(timeout=60)[0]
		out_b, err_b = build.communicate(timeout=60)
		out_s = sim.communicate(timeout=60)[0]
		self.assertIn("waiting for CPU", err_b)
		self.assertGreaterEqual(started_at(out_b, "build") - started_at(out_r, "render"), 1.8)
		self.assertGreaterEqual(started_at(out_s, "sim"), started_at(out_b, "build"))

	def test_the_child_knows_its_turn(self):
		code = "import os; print(os.environ.get('FL_QUEUE_HELD'))"
		r = subprocess.run([sys.executable, QUEUE, "run", "encode", "--", sys.executable, "-c", code], env=self.env,
			capture_output=True, text=True, timeout=30)
		self.assertEqual(r.stdout.strip(), "encode")


class TurnTest(unittest.TestCase):
	"""Whose turn it is, from the queue's files (every process here is this one, so alive)."""

	def setUp(self) -> None:
		self.dir = tempfile.TemporaryDirectory()
		env = {"FL_QUEUE_DIR": self.dir.name}
		self.env = patch.dict(os.environ, env)
		self.env.start()
		self.locks: list[machine_queue._FileLock] = []

	def tearDown(self) -> None:
		for lock in self.locks:
			lock.release()
		self.env.stop()
		self.dir.cleanup()

	def info(self, kind: str, since: float, **more: object) -> dict:
		cpu = machine_queue.KINDS[kind]["cpu"]
		return {"pid": os.getpid(), "label": f"{kind} {since:.0f}", "since": since, "kind": kind, "cpu": cpu, **more}

	def waits(self, kind: str, since: float, **more: object) -> dict:
		me = self.info(kind, since, **more)
		machine_queue._write_json(Path(self.dir.name) / f"wait-{kind}-{since:.0f}.json", me)
		return me

	def runs(self, kind: str) -> None:
		lock = machine_queue._FileLock(Path(self.dir.name) / f"{kind}-0.lock")
		self.assertTrue(lock.try_acquire())
		self.locks.append(lock)
		machine_queue._write_json(Path(self.dir.name) / f"{kind}-0.json", self.info(kind, 1))

	def test_the_longest_waiting_job_goes_next_whatever_its_kind(self):
		build = self.waits("build", 10)  # (it hasn't looked yet, so it has said nothing about why it waits)
		render = self.waits("render", 20)
		self.assertIn("build 10", machine_queue.cpu_short(50, render))
		self.assertEqual(machine_queue.cpu_short(40, build), "")

	def test_a_job_whose_own_slot_is_taken_holds_nobody_up(self):
		self.runs("encode")
		self.waits("encode", 10)  # its turn is after the running encode
		self.assertEqual(machine_queue.cpu_short(50, self.waits("render", 20)), "")

	def test_a_job_waiting_for_memory_nobody_here_will_free_holds_nobody_up(self):
		self.waits("render", 10, no_room=True)
		sim = self.waits("sim", 20)
		self.assertEqual(machine_queue.cpu_short(15, sim), "")  # nothing runs: only the computer's user can free it
		self.runs("encode")
		self.assertIn("render 10", machine_queue.cpu_short(15, sim))  # the encode's end may make room


class RoomTest(unittest.TestCase):
	def test_waits_for_memory(self):
		with patch.dict(os.environ, {"FL_QUEUE_RENDER_FREE_GB": "8", "FL_QUEUE_RENDER_FREE_VRAM_GB": "0"}), \
				patch.object(machine_queue, "free_ram", return_value=2 * machine_queue.GB):
			self.assertIn("2.0 GB of memory free", machine_queue.room_for("render"))
		with patch.dict(os.environ, {"FL_QUEUE_RENDER_FREE_GB": "1", "FL_QUEUE_RENDER_FREE_VRAM_GB": "4"}), \
				patch.object(machine_queue, "free_ram", return_value=2 * machine_queue.GB), \
				patch.object(machine_queue, "free_vram", return_value=1 * machine_queue.GB):
			self.assertIn("video memory", machine_queue.room_for("render"))

	def test_settings_come_from_the_environment(self):
		with patch.dict(os.environ, {"FL_QUEUE_RENDER_SLOTS": "2", "FL_QUEUE_SIM_CPU": "5"}):
			self.assertEqual(machine_queue.setting("render", "slots"), 2)
			self.assertEqual(machine_queue.setting("sim", "cpu"), 5)


class LaunchKindTest(unittest.TestCase):
	def test_profiles_queue_by_what_they_use(self):
		import argparse
		import launch
		ns = lambda profile, no_queue=False: argparse.Namespace(profile=profile, no_queue=no_queue)  # noqa: E731
		self.assertEqual(launch.queue_kind(ns("sim")), "sim")
		for p in ("shot", "look", "web"):
			self.assertEqual(launch.queue_kind(ns(p)), "render")
		self.assertIsNone(launch.queue_kind(ns("live")))
		self.assertIsNone(launch.queue_kind(ns("look", True)))


if __name__ == "__main__":
	unittest.main()
