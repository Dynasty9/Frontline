extends Node
## Plays a benchmark battle again from its orders (--play-orders=FILE, the file
## --record-orders kept). main.gd has already set the battle up from the file's
## first line (its seed, map, sides and levels), so the same battle starts; this
## gives the bot sides' orders at the ticks they were given then. Everything
## else (the AI commanders, every soldier's and crew's own drills) follows from
## the seed, so the battle comes out exactly as it was played, and a few KB of
## orders stand in for a recording of hundreds of MB. Watched in a window it is
## the battle itself; headless with --record-replay it makes the recording the
## website's viewer plays, when one is wanted.
##
## --check-replay=FOLDER compares every soldier and vehicle, at each of a
## recording's checkpoints, with what was recorded when the battle was played:
##   ORDERFEED checkpoint t=12.0 same=840 differ=0 missing=0
## and at the end ORDERFEED done checkpoints=N diverged_at=T|never (and quits).

var main: Node
var orders: Array = []  # [tick, peer, order], in the order given
var names: Array = []
var checkpoints: Dictionary = {}  # battle time in ticks -> {eid: snapshot bytes}
var last_time := -1.0
var next := 0
var checked := 0
var diverged := -1.0
var hooked := false


func _ready() -> void:
	var f := FileAccess.open(String(main.args.get("play-orders", "")), FileAccess.READ)
	if f == null:
		return
	var head: Variant = JSON.parse_string(f.get_line())
	names = head.get("names", []) if head is Dictionary else []
	while not f.eof_reached():
		var line := f.get_line()
		if line.is_empty():
			continue
		var o: Variant = JSON.to_native(JSON.parse_string(line))
		if o is Array and o.size() == 3 and o[2] is Dictionary:
			orders.append(o)
	if main.args.has("check-replay"):
		_load_checkpoints(String(main.args["check-replay"]))
	print("ORDERFEED orders=%d version=%s" % [orders.size(), head.get("version", "?") if head is Dictionary else "?"])


func _process(_dt: float) -> void:
	var world: Variant = main.get("world")
	if hooked and not (world and is_instance_valid(world)):
		# (back at the menu: this battle is over)
		queue_free()
		return
	if world and is_instance_valid(world) and not world.tick_hook.is_valid():
		hooked = true
		world.tick_hook = _before_tick.bind(world)
		for t in mini(2, names.size()):
			BotView.name_side(world, t, String(names[t]))


## At the start of each tick: the orders given since the last one (an order is
## logged with the ticks done when it came), after checking the state they found.
func _before_tick(world: World) -> void:
	if not checkpoints.is_empty() or last_time >= 0.0:
		_check(world)
	while next < orders.size() and int(orders[next][0]) <= world.battle_ticks:
		world.execute_cmd(int(orders[next][1]), (orders[next][2] as Dictionary).duplicate(true))
		next += 1


func _check(world: World) -> void:
	var key := roundi(world.time * 30.0)
	if checkpoints.has(key):
		_compare(world, checkpoints[key])
		checkpoints.erase(key)
	if world.time >= last_time + 0.01 or world.winner >= 0:
		print("ORDERFEED done checkpoints=%d diverged_at=%s orders_given=%d/%d" % [checked, "never" if diverged < 0 else "%.1f" % diverged, next, orders.size()])
		last_time = -1.0
		checkpoints.clear()
		TestRun.quit(get_tree())


func _load_checkpoints(folder: String) -> void:
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("index.json")))
	for entry: Variant in (index.get("chunks", []) if index is Dictionary else []):
		var body: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("%d.json" % int(entry.sequence))))
		var chunk := _decode(body if body is Dictionary else {})
		if chunk.is_empty():
			push_error("ORDERFEED: unreadable part %d of %s" % [int(entry.sequence), folder])
			return
		checkpoints[roundi(float(chunk.checkpoint.time) * 30.0)] = _records(chunk.checkpoint.snapshots)
		last_time = maxf(last_time, float(chunk.checkpoint.time))


func _compare(world: World, recorded: Dictionary) -> void:
	var live: Array = []
	for e: Entity in world.soldiers + world.vehicles:
		if not e.gone:
			live.append(e)
	var now := _records(world._build_snapshot(live, -1))
	var same := 0
	var differ := 0
	var missing := 0
	for e: Entity in live:
		if not recorded.has(e.eid):
			missing += 1
		elif recorded[e.eid] == now[e.eid]:
			same += 1
		else:
			differ += 1
	checked += 1
	if (differ or missing) and diverged < 0:
		diverged = world.time
	print("ORDERFEED checkpoint t=%.1f same=%d differ=%d missing=%d" % [world.time, same, differ, missing])


## Per-entity snapshot bytes from observer packets (World._build_snapshot).
func _records(packets: Array) -> Dictionary:
	var result := {}
	for packet: PackedByteArray in packets:
		var offset := 4
		while offset < packet.size():
			var id := packet.decode_u32(offset)
			var size: int = packet[offset + 4]
			result[id] = packet.slice(offset + 5, offset + 5 + size)
			offset += 5 + size
	return result


func _decode(body: Dictionary) -> Dictionary:
	var size := int(body.get("size", 0))
	if size < 1 or size > 64 * 1024 * 1024 or not body.get("data") is String:
		return {}
	var raw := Marshalls.base64_to_raw(body.data).decompress(size, FileAccess.COMPRESSION_ZSTD)
	# (data only: bytes_to_var never makes objects)
	var value: Variant = bytes_to_var(raw)
	return value if value is Dictionary else {}
