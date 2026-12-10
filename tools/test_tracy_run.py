"""Checks for tools/tracy_run.py's reading of a capture, with no Tracy needed:
python -m unittest discover -s tools -p test_tracy_run.py"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tracy_run  # noqa: E402

MS = 1_000_000
UNWRAPPED = "\n".join([
	"name\tsrc_file\tsrc_line\tns_since_start\texec_time_ns\tthread\tvalue",
	f"Main::iteration\tmain/main.cpp\t4922\t0\t{10 * MS}\t1\t",
	f"Main::iteration\tmain/main.cpp\t4922\t{20 * MS}\t{80 * MS}\t1\t",
	f"_process\tres://scripts/game/core/world.gd\t900\t{21 * MS}\t{50 * MS}\t1\t",
	f"vp\tres://scripts/game/core/world.gd\t300\t{22 * MS}\t{30 * MS}\t1\t",
	f"draw\tservers/rendering_server.cpp\t10\t{75 * MS}\t{20 * MS}\t1\t",
	f"worker job\tcore/thread.cpp\t5\t{21 * MS}\t{70 * MS}\t2\t",
])
STATS = "\n".join([
	"name\tsrc_file\tsrc_line\ttotal_ns\ttotal_perc\tcounts\tmean_ns\tmin_ns\tmax_ns\tstd_ns",
	f"Main::iteration\tmain/main.cpp\t4922\t{90 * MS}\t50\t2\t{45 * MS}\t{10 * MS}\t{80 * MS}\t0",
	f"vp\tres://scripts/game/core/world.gd\t300\t{30 * MS}\t10\t1\t{30 * MS}\t{30 * MS}\t{30 * MS}\t0",
])


class TracyRunTest(unittest.TestCase):
	def test_zones_nest_by_thread_and_time(self):
		roots = tracy_run.nest(tracy_run.zones_of(tracy_run.read_tsv(UNWRAPPED)))
		frames = tracy_run.slow_frames(roots, 5)
		self.assertEqual([f.ns for f in frames], [80 * MS, 10 * MS])
		slow = frames[0]
		self.assertEqual(sorted(k.name for k in slow.kids), ["_process", "draw"])  # (not the other thread's job)
		self.assertEqual([k.name for k in slow.kids[0].kids], ["vp"])

	def test_summary_names_the_slow_frame_and_its_parts(self):
		text = tracy_run.summarize(tracy_run.read_tsv(STATS), tracy_run.zones_of(tracy_run.read_tsv(UNWRAPPED)), 1, 10)
		self.assertIn("frame at 0.02 s:", text)
		self.assertIn("80.00 ms  Main::iteration", text)
		self.assertIn("30.00 ms  vp  (res://scripts/game/core/world.gd:300)", text)
		self.assertIn("10.00 ms  (in Main::iteration itself)", text)
		self.assertNotIn("frame at 0.00 s", text)  # (only the one asked for)


if __name__ == "__main__":
	unittest.main()
