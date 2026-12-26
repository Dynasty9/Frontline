"""Check the smoke test's evidence and exit handling without Godot or Tracy."""
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import tracy_smoke  # noqa: E402


class SmokeTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.out = Path(folder.name)
        self.messages = []
        self.times = [10000] * 175 + [16700, 16701, 33000, 50000, 51000]

    def run_child(self, cmd, **kwargs):
        if "--script" in cmd:
            for i, t in enumerate(self.times):
                kwargs["stdout"].write(f"SMOKE,{i},{t},5,{t-10},5,1\n".encode())
            return subprocess.CompletedProcess(cmd, 0)
        return subprocess.CompletedProcess(cmd, 0, self.export, "")

    def check_capture(self, early=None, code=0, data=b"trace", export="name\tcounts\nMain::iteration\t204\n"):
        self.export = export
        if data is not None:
            (self.out / "capture.tracy").write_bytes(data)
        with patch("tracy_smoke.time.sleep"), patch("tracy_smoke.subprocess.run", self.run_child), \
                patch("tracy_smoke.subprocess.Popen") as start:
            helper = start.return_value
            helper.poll.side_effect = [early, code, code]
            helper.wait.return_value = helper.returncode = code
            tracy_smoke.smoke(self.out, "godot", self.out, 8086, "gl_compatibility", self.messages.append)

    def test_keeps_all_frames_on_success_and_counts_strict_thresholds(self):
        self.check_capture()
        self.assertEqual(len((self.out / "frames.csv").read_text().splitlines()), 181)
        self.assertIn("p50=10.000ms p95=10.000ms p99=50.000ms >16.7ms=4 >33ms=2 >50ms=1", self.messages)

    def test_early_helper_exit_is_separate_from_godot(self):
        with self.assertRaisesRegex(ValueError, "capture failed"):
            self.check_capture(early=7, code=7, data=None)
        self.assertIn("capture before Godot: 7", self.messages)
        self.assertIn("Godot exit=0", self.messages)
        self.assertTrue((self.out / "frames.csv").is_file())

    def test_zero_exit_without_data_fails(self):
        with self.assertRaisesRegex(ValueError, "empty"):
            self.check_capture(data=b"")

    def test_unrelated_zones_do_not_pass(self):
        with self.assertRaisesRegex(ValueError, "no verified"):
            self.check_capture(export="name\tcounts\ndraw\t1\n")

    def test_partial_frame_log_fails(self):
        self.times.pop()
        with self.assertRaisesRegex(ValueError, "got 179"):
            self.check_capture()
