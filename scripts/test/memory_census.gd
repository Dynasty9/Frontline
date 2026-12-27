class_name MemoryCensus
extends RefCounted
## What the running game keeps in memory, by who holds it (`--memory-census`,
## with --perf-at): every object reachable from the scene tree and from the
## scripts' static variables is gone through once, and the size of the arrays,
## dictionaries and objects its variables hold is put down to that variable.
## The engine's own insides (physics bodies, a node's bookkeeping, meshes)
## can't be read from a script, so they are left in what's "not found".

## About what the engine takes for each thing a container holds, with its
## allocation's header (64-bit builds).
const ARRAY_BYTES := 24
const PAIR_BYTES := 96
const OBJECT_BYTES := 400
const EMPTY_BYTES := 100
## Values of the packed arrays, bytes each.
const PACKED := {TYPE_PACKED_BYTE_ARRAY: 1, TYPE_PACKED_INT32_ARRAY: 4, TYPE_PACKED_INT64_ARRAY: 8,
	TYPE_PACKED_FLOAT32_ARRAY: 4, TYPE_PACKED_FLOAT64_ARRAY: 8, TYPE_PACKED_STRING_ARRAY: 40,
	TYPE_PACKED_VECTOR2_ARRAY: 8, TYPE_PACKED_VECTOR3_ARRAY: 12, TYPE_PACKED_COLOR_ARRAY: 16, TYPE_PACKED_VECTOR4_ARRAY: 16}

var bytes: Dictionary[String, int] = {}  # "script.gd:variable" -> bytes
var held: Dictionary[String, int] = {}  # -> how many arrays, dictionaries and objects
var nodes: Dictionary[String, int] = {}  # node class -> how many
var _seen: Dictionary[int, bool] = {}  # objects, by instance id
var _big: Array = []  # large packed arrays already counted: two variables can share one
var _boxes: Dictionary[int, Array] = {}  # arrays and dictionaries already counted, by size
var _todo: Array[Object] = []
var _names: Dictionary[int, PackedStringArray] = {}  # script -> its variables


static func take(root: Node) -> MemoryCensus:
	var c := MemoryCensus.new()
	c._tree(root)
	c._drain()
	c._statics("res://scripts")
	c._drain()
	return c


func _tree(n: Node) -> void:
	nodes[n.get_class()] = nodes.get(n.get_class(), 0) + 1
	_object(n)
	for k in n.get_children(true):
		_tree(k)


func _object(o: Object) -> bool:
	var id := o.get_instance_id()
	if _seen.has(id):
		return false
	_seen[id] = true
	_todo.append(o)
	return true


func _drain() -> void:
	while not _todo.is_empty():
		var o: Object = _todo.pop_back()
		if not is_instance_valid(o):
			continue
		if o is Image:
			_add("(images)", (o as Image).get_data_size())
		var script: Script = o.get_script()
		if script == null or o is Script:
			continue
		var where := script.resource_path.get_file()
		if where == "":
			where = _outer(script)
		for v in _variables(script):
			_value(o.get(v), where + ":" + v, 0)


## A class inside another script has no path: its name, or its base's.
func _outer(script: Script) -> String:
	var called := String(script.get_global_name())
	return called if called != "" else "(inner %s)" % ",".join(_variables(script)).left(40)


func _variables(script: Script) -> PackedStringArray:
	var id := script.get_instance_id()
	if not _names.has(id):
		var out := PackedStringArray()
		for p in script.get_script_property_list():
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out.append(p.name)
		_names[id] = out
	return _names[id]


func _add(key: String, n: int) -> void:
	bytes[key] = bytes.get(key, 0) + n
	held[key] = held.get(key, 0) + 1


func _value(v: Variant, key: String, depth: int) -> void:
	var t := typeof(v)
	if PACKED.has(t):
		var n: int = len(v) * int(PACKED[t])
		if n >= 65536:
			for b: Variant in _big:
				if is_same(b, v):
					return
			_big.append(v)
		_add(key, n + 64)
	elif t == TYPE_ARRAY:
		var a: Array = v
		if _again(a, a.size()):
			return
		_add(key, a.size() * ARRAY_BYTES + EMPTY_BYTES)
		if depth < 12 and not a.is_empty() and not (a.is_typed() and a.get_typed_builtin() < TYPE_OBJECT):
			for x: Variant in a:
				_value(x, key, depth + 1)
	elif t == TYPE_DICTIONARY:
		var d: Dictionary = v
		if _again(d, d.size()):
			return
		_add(key, d.size() * PAIR_BYTES + EMPTY_BYTES * 2)
		if depth < 12:
			for k: Variant in d:
				_value(k, key, depth + 1)
				_value(d[k], key, depth + 1)
	elif t == TYPE_OBJECT and is_instance_valid(v):
		if _object(v) and not v is Node:
			_add(key, OBJECT_BYTES)


## Whether this very array or dictionary has been counted (one held twice).
func _again(v: Variant, n: int) -> bool:
	if n < 64:
		return false  # (small ones aren't worth the looking)
	var same: Array = _boxes.get_or_add(n, [])
	for b: Variant in same:
		if is_same(b, v):
			return true
	same.append(v)
	return false


func _statics(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_statics(folder + "/" + sub)
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd") or not ResourceLoader.has_cached(folder + "/" + file):
			continue
		var script: Script = load(folder + "/" + file)
		for line in FileAccess.get_file_as_string(folder + "/" + file).split("\n"):
			if line.begins_with("static var "):
				var called := line.substr(11).get_slice(":", 0).get_slice("=", 0).get_slice(" ", 0).strip_edges()
				_value(script.get(called), "static " + file + ":" + called, 0)


func print_out(least := 400000) -> void:
	var keys := bytes.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return bytes[a] > bytes[b])
	var sum := 0
	for k: String in keys:
		sum += bytes[k]
	var used := Performance.get_monitor(Performance.MEMORY_STATIC)
	print("MEMORY %.0f MB static (peak %.0f), %.0f MB of it found in scripts' variables, %.0f not found" % [used / 1e6, Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1e6, sum / 1e6, (used - sum) / 1e6])
	print("MEMORY nodes ", JSON.stringify(nodes))
	for k: String in keys:
		if bytes[k] >= least:
			print("MEMORY %8.1f MB %8d  %s" % [bytes[k] / 1e6, held[k], k])
