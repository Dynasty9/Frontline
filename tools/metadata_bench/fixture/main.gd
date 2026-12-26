extends Node
const Storage = preload("res://storage.gd")
const TEMP := 1 << 50
var compact: bool
var width: int
var tables := []
var base: int
var start: int


func compare(a: Dictionary, b: Storage) -> void:
	var expected := PackedInt64Array(a.keys())
	var actual := b.keys()
	expected.sort()
	actual.sort()
	assert(expected == actual)
	for id: int in a:
		assert(a[id] == b.required(id) and a.get(id, -1) == b.read(id))


func parity() -> void:
	var a := {}
	var b := Storage.new()
	var pool := [1, 127, 128, 129, 512, 65537, TEMP - 1, TEMP, TEMP + 1, TEMP + 65]
	for id: int in pool:
		assert(b.read(id) == -1)
		a[id] = 0
		b.put(id, 0)
		assert(b.read(id) == 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 137
	for i in 2000:
		var id: int = pool[rng.randi_range(0, pool.size() - 1)]
		if rng.randi() % 2:
			b.erase(id)
			a.erase(id)
			assert(b.read(id) == -1)
		else:
			var value := rng.randi_range(0, 65536)
			a[id] = value
			b.put(id, value)
		compare(a, b)
	for id: int in pool:
		a.erase(id)
		b.erase(id)
		compare(a, b)
	assert(b.pages.is_empty() and b.sparse.is_empty())
	print("MATCH 2000")


func record(stage: String, live: int, high: int) -> void:
	var retained := OS.get_static_memory_usage() - base
	var us := Time.get_ticks_usec() - start
	var pages := 0
	var slots := 0
	var fallback := 0
	if compact:
		for table: Storage in tables:
			pages += table.pages.size()
			slots += table.pages.size() * 128
			fallback += table.sparse.size()
	print(JSON.stringify([width, compact, stage, live * 3, high * 3, retained, us, pages, slots, fallback]))
	start = Time.get_ticks_usec()


func verify(first: int, last: int, stride: int, temporary: bool) -> void:
	for t: Variant in tables:
		var keys := PackedInt64Array(t.keys())
		keys.sort()
		var k := 0
		for i in range(first, last + 1):
			var present := (i - first) % stride == 0
			var value: int = t.read(i) if compact else t.get(i, -1)
			assert(value == ((i - 1) % 16384 if present else -1))
			if present:
				assert((t.required(i) if compact else t[i]) == value)
				assert(keys[k] == i)
				k += 1
		for i in 64:
			var value: int = t.read(TEMP + i) if compact else t.get(TEMP + i, -1)
			assert(value == (i if temporary else -1))
			if temporary:
				assert(keys[k] == TEMP + i)
				k += 1
		assert(k == keys.size())
	start = Time.get_ticks_usec()


func _ready() -> void:
	assert(ClassDB.class_exists("LandformRowsNative"))
	var args := OS.get_cmdline_user_args()
	width = int(args[0])
	compact = args[1] == "packed"
	parity()
	base = OS.get_static_memory_usage()
	start = Time.get_ticks_usec()
	for j in 3:
		if compact:
			var t := Storage.new()
			for id in range(1, width + 1):
				t.put(id, (id - 1) % 16384)
			tables.append(t)
		else:
			var d := {}
			for id in range(1, width + 1):
				d[id] = (id - 1) % 16384
			tables.append(d)
	record("fresh", width, width)
	verify(1, width, 1, false)
	for t: Variant in tables:
		for i in 64:
			if compact:
				t.put(TEMP + i, i)
			else:
				t[TEMP + i] = i
	record("temporary", width + 64, width)
	verify(1, width, 1, true)
	for t: Variant in tables:
		for i in 64:
			t.erase(TEMP + i)
		for id in range(1, width + 1):
			t.erase(id)
			if compact:
				t.put(id + width, (id + width - 1) % 16384)
			else:
				t[id + width] = (id + width - 1) % 16384
	record("turnover", width, 2 * width)
	verify(width + 1, 2 * width, 1, false)
	for t: Variant in tables:
		for i in width:
			if i % 32 != 0:
				t.erase(width + i + 1)
	record("fragmented", width >> 5, 2 * width)
	verify(width + 1, width * 2, 32, false)
	for t: Variant in tables:
		for i in range(0, width, 32):
			t.erase(width + i + 1)
	record("empty", 0, 2 * width)
	verify(1, 0, 1, false)
	print("PASS")
	get_tree().quit()
