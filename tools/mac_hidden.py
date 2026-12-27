"""The switches that make Godot render with no window on macOS.

Godot's `--embedded` draws to a surface meant for the editor's game view. Since 4.8 it
stops at startup unless it's told which editor it belongs to: a debugger it can connect
to, a window id and a process id. No editor is running here, so `args()` stands in for
one: it listens on a local port, accepts the game's connection, tells it how big its
view is and throws away whatever it sends. The game prints its log to the terminal as
usual.

    cmd = [godot, *mac_hidden.args("1280x720"), "--resolution", "1280x720", "--path", ...]

The size matters to the Compatibility renderer, whose surface is empty until the editor
gives it one; the others go by --resolution. The listener lives as long as this process,
so this process has to outlive the game. From a shell, or a tool that isn't in Python,
run the game through this script, which reads the size from --resolution:

    python3 tools/mac_hidden.py godot --resolution 1280x720 --path . ..."""
import os
import signal
import socket
import struct
import subprocess
import sys
import threading

# Godot's binary form of a value: its type, then its content (Variant::Type)
INT, STRING, VECTOR2I, ARRAY = 2, 4, 6, 28
MAIN_THREAD = 1


def _string(text: str) -> bytes:
	raw = text.encode()
	return struct.pack("<II", STRING, len(raw)) + raw + b"\0" * (-len(raw) % 4)


def _array(*items: bytes) -> bytes:
	return struct.pack("<II", ARRAY, len(items)) + b"".join(items)


def window_size_message(width: int, height: int) -> bytes:
	"""The editor's "your view is this big", as the debugger connection carries it."""
	body = _array(_string("embed:window_size"), struct.pack("<Ii", INT, MAIN_THREAD),
		_array(struct.pack("<Iii", VECTOR2I, width, height)))
	return struct.pack("<I", len(body)) + body


def _host(conn: socket.socket, hello: bytes) -> None:
	"""Reads until the game hangs up: unread messages would pile up in the game."""
	with conn:
		try:
			conn.sendall(hello)
			while conn.recv(1 << 16):
				pass
		except OSError:
			pass  # the game was killed


def _accept(server: socket.socket, hello: bytes) -> None:
	while True:
		conn, _ = server.accept()
		threading.Thread(target=_host, args=(conn, hello), daemon=True).start()


def args(size: str = "") -> list[str]:
	"""Godot's switches for a hidden render `size` ("1280x720") big. The window id only
	has to be something other than 0."""
	hello = b""
	if size:
		width, height = (int(v) for v in size.lower().split("x"))
		hello = window_size_message(width, height)
	server = socket.create_server(("127.0.0.1", 0))
	threading.Thread(target=_accept, args=(server, hello), daemon=True).start()
	return ["--embedded", "--remote-debug", f"tcp://127.0.0.1:{server.getsockname()[1]}", "--wid", "1",
		"--editor-pid", str(os.getpid()), "--ignore-error-breaks"]


def main() -> int:
	if len(sys.argv) < 2:
		sys.exit("usage: python3 tools/mac_hidden.py GODOT [GODOT ARGS...]")
	godot, *rest = sys.argv[1:]
	size = rest[rest.index("--resolution") + 1] if "--resolution" in rest[:-1] else ""
	proc = subprocess.Popen([godot, *args(size), *rest])
	signal.signal(signal.SIGTERM, lambda *_: proc.terminate())  # a caller's time limit ends the game too
	try:
		return proc.wait()
	except KeyboardInterrupt:
		proc.terminate()
		return 130


if __name__ == "__main__":
	sys.exit(main())
