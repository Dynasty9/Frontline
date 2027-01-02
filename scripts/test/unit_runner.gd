extends Node
## Runs the unit tests (tests/unit/*.gd, each a UnitTest) in this one Godot:
## a test costs what its own code costs, not an engine start and a battle load.
##
##   godot --headless --path . res://scripts/test/unit_runner.tscn
##   godot --headless --path . res://scripts/test/unit_runner.tscn -- --only=hnav,flight --grep=corridor
##
## --only runs the files named (without .gd), --skip all but those, --grep the tests whose
## "file.test" name contains the text. Each test gets a fresh instance of its
## file in the tree, before_each, the test (awaited, so it may wait on frames),
## after_each, and is freed. It fails on any error while it ran (TestRun counts
## them: failed checks, assert(), push_error, script errors). Afterwards the
## static settings it changed are put back (see _snapshot) and anything it left
## at the root is freed, so the next test starts as this one did.
##
## One line a test, for people and for tests/unit.test.mjs alike:
##   UNIT ok   hnav.test_cache_keeps_lru_order 12 ms
##   UNIT FAIL hnav.test_corridor_is_reused 40 ms
##   UNIT !    res://tests/unit/hnav.gd:31: nearby orders reuse a corridor
## then "UNIT DONE <tests> tests, <failed> failed", and exit code 1 if any did.

const DIR := "res://tests/unit/"

## Static vars put back after every test: [script, name, value]. Only the small
## ones (numbers, strings, vectors, short arrays and dictionaries): settings a
## test turns, not the caches a class fills as it goes.
var _statics: Array = []


func _ready() -> void:
	TestRun.watch()
	var only := PackedStringArray()
	var skip := PackedStringArray()
	var grep := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",", false)
		elif a.begins_with("--skip="):
			skip = a.trim_prefix("--skip=").split(",", false)
		elif a.begins_with("--grep="):
			grep = a.trim_prefix("--grep=")
	_snapshot()
	var tests := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(DIR)).filter(func(f: String) -> bool: return f.ends_with(".gd"))
	files.sort()
	for f: String in files:
		var file := f.get_basename()
		if (not only.is_empty() and not file in only) or file in skip:
			continue
		var script: GDScript = load(DIR + f)
		if script == null or not script.can_instantiate():
			print("UNIT FAIL %s (does not load)" % file)
			failed += 1
			continue
		for m in _tests(script):
			var nm := "%s.%s" % [file, m]
			if grep != "" and not grep in nm:
				continue
			tests += 1
			if not await _run(script, m, nm):
				failed += 1
	print("UNIT DONE %d tests, %d failed" % [tests, failed])
	# the models kept from battle to battle (tree shapes, vehicles in stock)
	# are let go, so the run ends with nothing left over. (Loaded by path:
	# naming them here would compile them, and all they name, before any
	# test, and so in another order than the game does)
	load("res://scripts/game/structures/models/tree_models.gd").call("clear_tree_shapes")
	load("res://scripts/test/roster_models.gd").call("clear")
	load("res://scripts/game/vehicles/models/vehicle_models.gd").call("clear_stock")
	load("res://scripts/game/rendering/sliced_build.gd").call("reap", true)
	get_tree().quit(1 if failed > 0 or tests == 0 else 0)


## The file's test_* methods, in the order they're written.
func _tests(script: GDScript) -> Array[String]:
	var out: Array[String] = []
	for m in script.get_script_method_list():
		var n := String(m.name)
		if n.begins_with("test_") and not n in out:
			out.append(n)
	return out


func _run(script: GDScript, method: String, nm: String) -> bool:
	var errors0 := TestRun.script_errors
	var at_root := get_tree().root.get_children()
	var orphans := Node.get_orphan_node_ids()
	var t0 := Time.get_ticks_usec()
	print("UNIT run  %s" % nm)  # (the last one printed, if a test hangs)
	var t: Node = script.new()
	t.name = nm.validate_node_name()
	add_child(t)
	if t.has_method("before_each"):
		await t.before_each()
	await t.call(method)
	if t.has_method("after_each"):
		await t.after_each()
	if is_instance_valid(t):
		t.free()
	for n in get_tree().root.get_children():
		if not n in at_root:
			n.free()
	_free_left_behind(orphans)
	var errors := TestRun.script_errors - errors0
	_restore()
	print("UNIT %s %s %d ms" % ["ok  " if errors == 0 else "FAIL", nm, (Time.get_ticks_usec() - t0) / 1000])
	if errors > 0:
		for e: Variant in TestRun.recent.slice(-mini(errors, TestRun.recent.size())):
			# (a failed check names its own line: drop where it was raised)
			print("UNIT !    %s" % (e.substr(e.find(": ") + 2) if e.begins_with("res://scripts/test/unit_test.gd") else e))
	return errors == 0


## Frees the battles and men a test made and left out of the tree (a World,
## a Soldier, a Squad's members): nothing else would, and each was reported
## as leaked when the run ended. Only those: a cache's own nodes stay.
func _free_left_behind(before: Array[int]) -> void:
	var known := {}
	for id: int in before:
		known[id] = true
	for id: int in Node.get_orphan_node_ids():
		if known.has(id):
			continue
		var n := instance_from_id(id) as Node
		if is_instance_valid(n) and n.get_parent() == null and (n is World or n is Entity):
			n.free()


## Remembers every global class's small static vars as they start out.
func _snapshot() -> void:
	var rx := RegEx.create_from_string("(?m)^static var (\\w+)")
	for c in ProjectSettings.get_global_class_list():
		var path := String(c.path)
		# (not the tests' own bookkeeping, nor the tests themselves)
		if not path.ends_with(".gd") or path.begins_with(DIR) or path.begins_with("res://scripts/test/"):
			continue
		var script: GDScript = load(path)
		if script == null:
			continue
		for m in rx.search_all(script.source_code):
			var v: Variant = script.get(m.get_string(1))
			if _small(v):
				_statics.append([script, m.get_string(1), _copy(v)])


func _restore() -> void:
	Engine.time_scale = 1.0
	for s: Variant in _statics:
		var script: GDScript = s[0]
		var now: Variant = script.get(s[1])
		# A static that now holds objects is a cache (materials, textures)
		# other caches have taken from: emptying it would leave the two apart.
		if now != s[2] and not _holds_objects(now):
			script.set(s[1], _copy(s[2]))


static func _small(v: Variant) -> bool:
	match typeof(v):
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR:
			return true
		TYPE_ARRAY:
			return v.size() <= 64 and v.get_typed_builtin() != TYPE_OBJECT and not _holds_objects(v)
		TYPE_DICTIONARY:
			return v.size() <= 64 and v.get_typed_value_builtin() != TYPE_OBJECT and not _holds_objects(v)
	return false


static func _holds_objects(v: Variant) -> bool:
	# A test may have freed a node still in a cache. Checking its class
	# with "is" would raise another error and hide the original failure.
	if typeof(v) == TYPE_OBJECT:
		return is_instance_valid(v)
	if v is Array:
		for x: Variant in v:
			if _holds_objects(x):
				return true
	elif v is Dictionary:
		for k: Variant in v:
			if _holds_objects(k) or _holds_objects(v[k]):
				return true
	return false


static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else v
