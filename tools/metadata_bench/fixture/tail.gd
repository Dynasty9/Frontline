extends Node
const Storage = preload("storage.gd")
const TEMP := 1 << 50
var width: int
var packed: bool
var t: Variant


func report(phase: String, op: String, a: PackedInt64Array) -> void:
	a.sort()
	var p := []
	for q: float in [0.50, 0.95, 0.99, 1.0]:
		p.append(a[ceili(q * a.size()) - 1])
	print(JSON.stringify([width, packed, phase, op, a.size(), p]))


func write_batch(first: int) -> int:
	var start := Time.get_ticks_usec()
	if packed:
		for i in 64:
			t.put(first + i, i)
	else:
		for i in 64:
			t[first + i] = i
	return Time.get_ticks_usec() - start


func erase_batch(first: int) -> int:
	var start := Time.get_ticks_usec()
	for i in 64:
		t.erase(first + i)
	return Time.get_ticks_usec() - start


func new_table() -> Variant:
	if packed:
		return Storage.new()
	return {}


func _ready() -> void:
	assert(ClassDB.class_exists("LandformRowsNative"))
	var args := OS.get_cmdline_user_args()
	width = int(args[0])
	packed = args[1] == "packed"
	t = new_table()
	var writes := PackedInt64Array()
	var erases := PackedInt64Array()
	for first in range(1, width + 1, 64):
		writes.append(write_batch(first))
	report("fresh", "write", writes)
	writes.clear()
	for i in 512:
		writes.append(write_batch(TEMP))
		erases.append(erase_batch(TEMP))
	report("temporary", "write", writes)
	report("temporary", "erase", erases)
	writes.clear()
	erases.clear()
	for first in range(1, width + 1, 64):
		erases.append(erase_batch(first))
		writes.append(write_batch(first + width))
	report("turnover", "write", writes)
	report("turnover", "erase", erases)
	assert(t.keys().size() == width)
	for i in width:
		var key := i + 1 + width
		assert((t.required(key) if packed else t[key]) == (i & 63))
	erases.clear()
	for first in range(width + 1, width * 2 + 1, 64):
		if first + 63 == width + (width >> 1):
			for i in 63:
				t.erase(first + i)
			var start := Time.get_ticks_usec()
			t.erase(first + 63)
			var us := Time.get_ticks_usec() - start
			print(JSON.stringify([width, packed, "half", "erase", 1, [us]]))
		else:
			erases.append(erase_batch(first))
	report("drain", "erase", erases)
	assert(t.keys().is_empty())
	t = new_table()
	var before := OS.get_static_memory_usage()
	for i in 4096:
		var key := 1 + i * 4099
		if packed:
			t.put(key, i)
		else:
			t[key] = i
	var delta := OS.get_static_memory_usage() - before
	print(JSON.stringify([width, packed, "isolated", "bytes", 4096, [delta]]))
	assert(t.keys().size() == 4096)
	print("PASS")
	get_tree().quit()
