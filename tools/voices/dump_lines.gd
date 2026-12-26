extends SceneTree
## Writes the scripts' tables of spoken lines as JSON, for lines.py:
## godot --headless --path . -s tools/voices/dump_lines.gd -- OUT.json

const TABLES := ["soldiers/barks", "soldiers/personality", "soldiers/veterancy", "soldiers/soldier_downtime", "map/pet"]


func _init() -> void:
	var out := {}
	for table: String in TABLES:
		out[table] = (load("res://scripts/game/%s.gd" % table) as GDScript).get_script_constant_map()
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	quit()
