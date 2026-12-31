"""Checks for tools/launch.py that don't start the game: python -m unittest tools/test_launch.py"""
import contextlib
import io
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import launch  # noqa: E402


def dry(*argv: str) -> str:
	out = io.StringIO()
	with patch.object(sys, "argv", ["launch.py", *argv]), patch.object(launch, "find_godot", return_value="godot"), \
			contextlib.redirect_stdout(out):
		assert launch.main() == 0
	return out.getvalue()


class AbsolutizeTest(unittest.TestCase):
	def test_output_paths_become_absolute(self):
		cwd = Path.cwd()
		self.assertEqual(launch.absolutize("--screenshot=build/a.png", cwd), f"--screenshot={(cwd / 'build/a.png').resolve()}")
		self.assertEqual(launch.absolutize("--frames=build/clips", cwd), f"--frames={(cwd / 'build/clips').resolve()}")
		self.assertEqual(launch.absolutize("out.avi", cwd), str((cwd / "out.avi").resolve()))

	def test_other_switches_are_left_be(self):
		for arg in ("--scenario=attack", "--focus=-84,24", "--set=volume:0.8", "--manual=support,mortar,0",
				"--photo-shot=user://x.png", "--ai-difficulty=0:veteran", "--quit-after", "300", "--seed=3",
				"--pilot-aim=17.0-23.5/26.8-28.6"):
			self.assertEqual(launch.absolutize(arg, Path.cwd()), arg)


class ProfileTest(unittest.TestCase):
	def test_sim_is_headless_in_the_checkout(self):
		cmd = dry("sim", "--dry-run", "--", "--scenario=attack")
		self.assertIn("--headless", cmd)
		self.assertNotIn("--resolution", cmd)
		self.assertIn(str(launch.REPO), cmd)

	def test_rendered_profiles_are_quiet_and_put_the_callers_switches_last(self):
		cmd = dry("shot", "--dry-run", "--", "--preset=high")
		self.assertIn("--audio-driver Dummy", cmd)
		self.assertIn("--max-fps 60", cmd)
		self.assertLess(cmd.index("--preset=low"), cmd.index("--preset=high"))

	def test_minimized_fallback_uses_a_shadow_and_offscreen(self):
		cmd = dry("look", "--window", "minimized", "--dry-run", "--", "--x")
		self.assertIn("--offscreen", cmd)
		self.assertIn("frontline-launch", cmd)
		shadow = Path(cmd.split("--path ")[1].split(" ")[0].strip('"'))
		self.assertIn("window/size/no_focus=true", (shadow / "override.cfg").read_text())
		self.assertTrue((shadow / "scripts" / "main.gd").exists())

	def test_film_records_at_cinematic(self):
		cmd = dry("film", "--dry-run", "--", "--x")
		self.assertIn("--preset=cinematic", cmd)
		self.assertIn("--resolution 1600x900", cmd)
		self.assertIn("--audio-driver Dummy", cmd)

	def test_live_has_a_window_and_sound(self):
		cmd = dry("live", "--dry-run")
		self.assertNotIn("Dummy", cmd)
		self.assertNotIn("--headless", cmd)


if __name__ == "__main__":
	unittest.main()


class SettingTest(unittest.TestCase):
	def test_a_setting_goes_into_the_override(self):
		self.assertEqual(launch.settings_override(["rendering/lights_and_shadows/contact_shadow/enabled=true"]),
			"[rendering]\n\nlights_and_shadows/contact_shadow/enabled=true\n")

	def test_a_bad_setting_is_refused(self):
		with self.assertRaises(SystemExit):
			launch.settings_override(["enabled=true"])

	def test_a_setting_runs_from_a_shadow(self):
		cmd = dry("look", "--dry-run", "--setting", "rendering/lights_and_shadows/contact_shadow/enabled=true", "--", "--seed=3")
		self.assertNotIn(str(launch.REPO) + " ", cmd)
		self.assertIn("frontline-launch", cmd)
