"""Checks for tools/mac_hidden.py that don't start the game: python -m unittest tools/test_mac_hidden.py"""
import socket
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mac_hidden  # noqa: E402


class MacHiddenTest(unittest.TestCase):
	def test_switches_name_a_debugger_a_window_and_an_editor(self):
		args = mac_hidden.args()
		self.assertIn("--embedded", args)
		for switch in ("--wid", "--editor-pid"):  # Godot 4.8 refuses 0 for either
			self.assertGreater(int(args[args.index(switch) + 1]), 0)
		self.assertRegex(args[args.index("--remote-debug") + 1], r"^tcp://127\.0\.0\.1:\d+$")
		self.assertNotIn("--debug", args)  # it would replace the connection with the terminal's debugger

	def test_games_are_told_their_size_and_never_wait_to_send(self):
		args = mac_hidden.args("1280x720")
		port = int(args[args.index("--remote-debug") + 1].rsplit(":", 1)[1])
		hello = mac_hidden.window_size_message(1280, 720)
		for game in [socket.create_connection(("127.0.0.1", port), timeout=10) for _ in range(3)]:
			with game:
				game.sendall(b"x" * (4 << 20))  # far more than the socket buffers hold
				self.assertEqual(game.recv(len(hello), socket.MSG_WAITALL), hello)

	def test_the_size_message_is_what_godot_writes(self):
		# var_to_bytes(["embed:window_size", 1, [Vector2i(1280, 720)]]) in Godot 4.8, after its length
		self.assertEqual(mac_hidden.window_size_message(1280, 720).hex(), "400000001c000000030000000400000011000000656d6265643a77696e646f775f73697a6500000002000000010000001c000000010000000600000000050000d0020000")

	def test_running_through_the_script_passes_the_switches_and_the_exit_code(self):
		with tempfile.TemporaryDirectory() as folder:
			game = Path(folder) / "game"
			game.write_text('#!/bin/sh\necho "$@"\nexit 7\n')
			game.chmod(0o755)
			run = subprocess.run([sys.executable, mac_hidden.__file__, str(game), "--path", "x"], capture_output=True, text=True)
		self.assertEqual(run.returncode, 7)
		self.assertRegex(run.stdout, r"^--embedded --remote-debug tcp://127.0.0.1:\d+ .*--path x$")


if __name__ == "__main__":
	unittest.main()
