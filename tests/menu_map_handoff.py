"""Offline menu handoff regression; no game, sockets, or production autoloads.

Run from the repository root with GODOT pointing at standard Godot 4.8:
python tools/machine_queue.py run sim --label "Menu handoff" -- python tests/menu_map_handoff.py

Only menu callback bodies and the setting setter are compiled in a temporary
project. Feature detection and service boundaries are inert; this is not an
exported-browser or full-menu integration test.
"""
import os
from pathlib import Path
import re
import subprocess
import tempfile
import unittest
import json

ROOT = Path(__file__).resolve().parents[1]


def function(source, name):
    match = re.search(r"^(?:static )?func " + re.escape(name) + r"\(.*?(?=\n\n|\Z)", source, re.M | re.S)
    if match is None:
        raise AssertionError(f"Missing function: {name}")
    return match.group(0).removeprefix("static ") + "\n"

PREAMBLE = """extends Control
var WEB = true
var LocalServer := preload("res://local_stub.gd").new()
var Settings := preload("res://settings_stub.gd").new()
var _map_key := ""
var _map_size := 1024
var status := Label.new()
var where := OptionButton.new()
var concept := Label.new()
var dimensions: OptionButton = null
var hint_keys: Array = []
var Net := preload("res://net_stub.gd").new()
func _ai_level() -> String:
	return "synthetic-level"
func _hint_battle() -> void:
	hint_keys.append(_map_key)
func setup() -> void:
	add_child(status)
	add_child(where)
	add_child(concept)
	var maps := premade_maps()
	where.add_item("Generated")
	for m: Array in maps:
		where.add_item(String(m[1]))
"""

NET = """extends RefCounted
const DEFAULT_PORT = 12345
var settings: Dictionary = {"map": "", "unrelated": "keep", "map_size": 1024}
var starts: Array = []
var calls: Array = []
var failures := 0
func host_game(port: int, side: int) -> int:
	calls.append([port, side])
	return ERR_CANT_CREATE if calls.size() <= failures else OK
__SETTER__
func start_game() -> void:
	starts.append(settings.duplicate(true))

class ServerFlag:
	extends RefCounted
	var server := true
	func is_server() -> bool:
		return server
var multiplayer := ServerFlag.new()
var broadcasts := 0
var held := false
var asked := false
func _held(_kind: String, _values: Dictionary) -> bool:
	return held
func _ask_host(_method: String, _args: Array) -> bool:
	return asked
func _herd_to_locked_side() -> void:
	assert(false, "Unexpected unrelated setting")
func _broadcast_lobby() -> void:
	broadcasts += 1
"""

LOCAL = """extends RefCounted
var calls: Array = []
func launch(options: Dictionary, side: int) -> int:
	calls.append([options.duplicate(true), side])
	return OK
"""

SETTINGS = """extends RefCounted
func get_v(_key: String) -> String:
	return "neutral-country"
"""

TEST = """extends SceneTree
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var menu = load("res://menu.gd").new()
	root.add_child(menu)
	menu.setup()
	check(menu.where.item_count == 3, "Web picker has Generated plus two small entries")
	check(menu.premade_maps().map(func(x): return x[0]) == ["neutral_alpha", "neutral_beta"], "larger catalogue entry excluded")
	for callback: String in ["_single_player", "_observe"]:
		var button := Button.new()
		menu.add_child(button)
		button.pressed.connect(Callable(menu,callback))
		for index: int in [1, 2, 0, 1]:
			menu.where.select(index)
			menu.where.item_selected.emit(index)
			var expected := "neutral_alpha" if index == 1 else "neutral_beta" if index == 2 else ""
			check(menu._map_key == expected, callback+" picker state "+str(index))
			check(menu.hint_keys.back() == expected, callback+" hint receives selection")
			menu.Net.settings["map"] = "" # inert fresh host's default
			menu.Net.calls.clear()
			button.pressed.emit()
			var sent: Dictionary = menu.Net.starts.back()
			print("TRACE ", callback, " selected=", expected, " handed_to_start=", sent.get("map", "<absent>"))
			check(sent.map == expected, callback+" handoff "+str(index))
			check(sent.ai_fill == true and sent.ai_difficulty == "synthetic-level", "existing settings preserved")
			check(sent.unrelated == "keep" and sent.map_size == 1024, "other settings untouched")
			check(menu.Net.calls == [[12345, -1 if callback == "_observe" else 0]], "host request unchanged")
		# Explicit stale-state reset control, independent of host defaults.
		menu.Net.settings["map"] = "neutral_beta"
		menu.where.item_selected.emit(0)
		button.pressed.emit()
		check(menu.Net.starts.back().map == "", "Generated explicitly clears prior key")
		menu.Net.calls.clear()
		menu.Net.failures = 2
		button.pressed.emit()
		check(menu.Net.calls.size() == 3 and menu.Net.calls.back()[0] == 12347, "retry success uses third port")
		menu.Net.calls.clear()
		menu.Net.failures = 5
		var count: int = menu.Net.starts.size()
		var saved: Dictionary = menu.Net.settings.duplicate(true)
		button.pressed.emit()
		check(menu.Net.calls.size() == 5 and menu.Net.starts.size() == count, "five failures never start")
		check(menu.Net.settings == saved and menu.status.text.contains("Could not start"), "failed host preserves settings and error")
		menu.Net.failures = 0
		button.free()
	for guard: String in ["held", "asked", "server"]:
		menu.Net.held = guard == "held"
		menu.Net.asked = guard == "asked"
		menu.Net.multiplayer.server = guard != "server"
		var prior: Dictionary = menu.Net.settings.duplicate(true)
		var broadcasts: int = menu.Net.broadcasts
		menu.Net.set_setting("map", "must-not-store")
		check(menu.Net.settings == prior and menu.Net.broadcasts == broadcasts, "exact setter guard " + guard)
	menu.Net.held = false
	menu.Net.asked = false
	menu.Net.multiplayer.server = true
	menu.WEB = false
	check(menu.premade_maps().size() == 3, "desktop catalogue retains larger entry")
	for callback: String in ["_single_player", "_observe"]:
		for index: int in [1, 0]:
			menu.where.item_selected.emit(index)
			var starts: int = menu.Net.starts.size()
			menu.call(callback)
			var sent: Dictionary = menu.LocalServer.calls.back()[0]
			check(sent.get("map", "") == ("neutral_alpha" if index else ""), "desktop selection preserved")
			check(sent.has("map") == (index > 0), "desktop generated omits map key")
			check(menu.Net.starts.size() == starts, "desktop avoids Web start")
	menu.free()
	print("RESULT checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
"""


class MenuMapHandoff(unittest.TestCase):
    def test_selected_map_reaches_start(self):
        source = (ROOT / "scripts/ui/menu/menu.gd").read_text(encoding="utf-8")
        network = (ROOT / "scripts/autoload/net.gd").read_text(encoding="utf-8")
        start = source.index("\twhere.item_selected.connect")
        picker = source[start:source.index("\n\tvar fill :=", start)]
        body = PREAMBLE + picker + "\n\n"
        for name in ("premade_maps", "_battle_options", "_single_player", "_observe"):
            body += function(source, name).replace('OS.has_feature("web")', "WEB") + "\n"
        with tempfile.TemporaryDirectory(prefix="menu-map-handoff-") as directory:
            fixture = Path(directory)
            files = {
                "project.godot": 'config_version=5\n[application]\nconfig/name="Inert menu map handoff"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n',
                "menu.gd": body,
                "net_stub.gd": NET.replace("__SETTER__", function(network, "set_setting")),
                "local_stub.gd": LOCAL,
                "settings_stub.gd": SETTINGS,
                "test.gd": TEST,
            }
            for name, content in files.items():
                (fixture / name).write_text(content, encoding="utf-8")
            maps = fixture / "maps"
            maps.mkdir()
            entries = [("neutral_alpha", 1024), ("neutral_large", 2048), ("neutral_beta", 1024)]
            (maps / "maps.json").write_text(json.dumps([key for key, _ in entries]))
            for key, size in entries:
                (maps / f"{key}.json").write_text(json.dumps({"name": key, "concept": "Synthetic", "size": size}))
            env = dict(os.environ)
            for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
                folder = fixture / key
                folder.mkdir()
                env[key] = str(folder)
            result = subprocess.run(
                [os.environ.get("GODOT", "godot"), "--headless", "--path", str(fixture), "--script", "test.gd"],
                env=env, capture_output=True, text=True, timeout=20, check=False,
            )
            log = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, log)
            self.assertNotRegex(log, r"SCRIPT ERROR|ERROR:|FAIL |leaked", log)
            self.assertIn("RESULT checks=74 failures=0", log)


if __name__ == "__main__":
    unittest.main()
