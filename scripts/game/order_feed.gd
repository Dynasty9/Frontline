extends Node
## Plays a battle again from its orders (--play-orders=FILE: a .flr file
## BattleOrders kept, or a benchmark battle's --record-orders file). main.gd has
## already set the battle up from the file's first line (its start settings, or
## for an older benchmark file the command line it was started with), so the
## same battle starts; this gives every input a person or program gave, at the
## ticks they were given. Everything else (the AI commanders, every soldier's
## and crew's own drills) follows from the seed, so the battle comes out exactly
## as it was played.
##
## A battle kept with its start settings is driven here, a tick a physics
## frame (World.driven), each tick as long as the one it was played with (the
## speed it was played at changes that). Headless with
## --record-replay it makes the recording the replay viewer watches while it's
## being made (main.watch_orders), and quits at the battle's end:
##   ORDERFEED done t=612.0 ticks=18360 orders=211 fingerprints=306/306 drift=never
## Every 2 s of battle the orders file holds a fingerprint of the battle as it
## was played (BattleOrders.fingerprint): each one is compared as the replay
## reaches it, and verify.json in the recording tells the viewer the result.
##
## --check-replay=FOLDER compares every soldier and vehicle, at each of a
## recording's checkpoints, with what was recorded when the battle was played:
##   ORDERFEED checkpoint t=12.0 same=840 differ=0 missing=0
## and at the end ORDERFEED done checkpoints=N diverged_at=T|never (and quits).

## How long a battle won is played on, so its recording shows the end.
const AFTER_END_TICKS := 90

var main: Node
var head := {}
var orders: Array = []  # [tick, peer, input], in the order given
var own: Array = []  # the host's own player's hands: given after the vehicles' (World.late_hook)
var speeds: Array = []  # [tick, dt]: from that tick on, each tick covers dt
var names: Array = []
var idle := 0
var idle_dt := 0.0
var end_tick := -1
var end_winner := -1
var dt := 0.033333335
var checkpoints: Dictionary = {}  # battle time in ticks -> {eid: snapshot bytes}
var last_time := -1.0
var next := 0
var next_own := 0
var next_speed := 0
var checked := 0
var diverged := -1.0
var hooked := false
var drive := false
var done := false
var won_at := -1
var sums: Dictionary = {}  # tick -> the battle's fingerprint then, as it was played (BattleOrders.fingerprint)
var matched := 0
var summed := 0  # fingerprints compared so far
var drift_at := -1.0  # battle time the replay first stopped matching (-1: never)


func _ready() -> void:
	var f := FileAccess.open(String(main.args.get("play-orders", "")), FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_line())
	head = parsed if parsed is Dictionary else {}
	names = head.get("names", [])
	drive = head.has("settings")
	dt = World.SIMULATION_STEP
	var last := 0
	while not f.eof_reached():
		var line := f.get_line()
		if line.is_empty():
			continue
		var o: Array = BattleOrders.parse_line(line)
		if o.is_empty():
			continue
		var d: Dictionary = o[2]
		var at := int(o[0])
		last = maxi(last, at)
		match String(d.get("t", "")):
			"@idle":
				idle = int(d.n)
				idle_dt = float(d.dt)
			"@dt":
				speeds.append([at, float(d.dt)])
			"@at":
				pass
			"@sum":
				sums[at] = int(d.h)
			"@end":
				end_tick = at
				end_winner = int(d.get("winner", -1))
			"@pilot":
				if bool(d.get("own", false)):
					own.append(o)
				else:
					orders.append(o)
			_:
				orders.append(o)
	if end_tick < 0:
		# (the game stopped without saying how the battle ended: as far as it was played)
		end_tick = last
	if main.args.has("check-replay"):
		_load_checkpoints(String(main.args["check-replay"]))
	print("ORDERFEED orders=%d version=%s" % [orders.size() + own.size(), head.get("version", "?")])


func _process(_dt: float) -> void:
	var world: World = main.get("world")
	if hooked and not (world and is_instance_valid(world)):
		# (back at the menu: this battle is over)
		queue_free()
		return
	if not (world and is_instance_valid(world)) or not world.srv:
		return
	if not hooked:
		hooked = true
		world.tick_hook = _before_tick.bind(world)
		world.late_hook = _late.bind(world)
		world.driven = drive
		world.child_rules = bool(head.get("child", false))
		for t in mini(2, names.size()):
			BotView.name_side(world, t, String(names[t]))


## One tick a physics frame, as the battle was played: the sim's rays see the
## physics world as stepped since the last tick (one step a tick, more than
## one and things moved in it can't be seen where they are). Headless with
## --fixed-fps the frames come as fast as the computer goes.
func _physics_process(_dt: float) -> void:
	var world: World = main.get("world")
	if not hooked or not drive or done or not (world and is_instance_valid(world)) or world.building or not world.loaded:
		return
	if idle > 0:
		# (the ticks the battle's host ran holding the battle for its player to load)
		world._local_loading = true
		world._simulate(idle_dt)
		world._local_loading = false
		idle -= 1
		return
	while next_speed < speeds.size() and int(speeds[next_speed][0]) <= world.battle_ticks:
		dt = float(speeds[next_speed][1])
		next_speed += 1
	world._simulate(dt)
	if not is_instance_valid(world) or done:
		return
	if world.winner >= 0 and won_at < 0:
		won_at = world.battle_ticks
	if (won_at >= 0 and world.battle_ticks >= won_at + AFTER_END_TICKS) or (end_winner < 0 and world.battle_ticks >= end_tick and won_at < 0):
		_finish(world)


## At the start of each tick: the inputs given since the last one (an input is
## logged with the ticks done when it came), after checking the state they found.
func _before_tick(world: World) -> void:
	if not checkpoints.is_empty() or last_time >= 0.0:
		_check(world)
	while next < orders.size() and int(orders[next][0]) <= world.battle_ticks:
		_give(world, int(orders[next][1]), (orders[next][2] as Dictionary).duplicate(true))
		next += 1
	if sums.has(world.battle_ticks):
		_check_sum(world, int(sums[world.battle_ticks]))
	if OS.has_environment("FL_STATE_DUMP") and world.battle_ticks in [0, 1, 2, 3, 5, 10, 20, 30, 45, 60]:
		_dump_state(world)


func _dump_state(world: World) -> void:
	var path := OS.get_environment("FL_STATE_DUMP")
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	var g := func(v: float) -> String:
		var b := PackedByteArray()
		b.resize(8)
		b.encode_double(0, v)
		return "%.6f/%s" % [v, b.hex_encode()]
	var lines: PackedStringArray = []
	lines.append("TICK %d time=%s rng=%d seed=%d" % [world.battle_ticks, g.call(world.time), world.rng.state, world.rng.seed])
	if world.terrain:
		var t := world.terrain
		lines.append("terrain base=%s cov=%s solid=%s woods=%s slopes=%s vslopes=%s dh=%s" % [_md5(t.base), _md5(t.cov), _md5(t.solid), _md5(t.woods), _md5(t.slopes.to_byte_array()), _md5(t.vehicle_slopes.to_byte_array()), _md5(t.dh.to_byte_array())])
		if t.landform:
			lines.append("landform heights=%s" % _md5(t.landform.heights.to_byte_array()) if "heights" in t.landform else "landform ?")
	var sp := PackedFloat64Array()
	for s: Structure in world.structures:
		if is_instance_valid(s):
			sp.append_array([s.global_position.x, s.global_position.y, s.global_position.z])
	lines.append("structures n=%d md5=%s" % [sp.size() / 3, _md5(sp.to_byte_array())])
	for e: Entity in world.soldiers + world.vehicles:
		if e.gone:
			continue
		var p := e.global_position
		lines.append("E %d t=%d hp=%s pos=%s,%s,%s yaw=%s snap=%s" % [e.eid, e.team, g.call(e.hp), g.call(p.x), g.call(p.y), g.call(p.z), g.call(e.global_rotation.y), _md5(_snap(world, e))])
	f.store_string("\n".join(lines) + "\n")
	f.close()


func _snap(world: World, e: Entity) -> PackedByteArray:
	var out := PackedByteArray()
	for packet: PackedByteArray in world._build_snapshot([e], -1):
		out.append_array(packet)
	return out


func _md5(b: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(b)
	return ctx.finish().hex_encode()


## The battle as replayed against its fingerprint as played: the replay says
## (ORDERFEED, and the viewer through verify.json) whether it is still the same battle.
func _check_sum(world: World, played: int) -> void:
	summed += 1
	var ok := BattleOrders.fingerprint(world) == played
	if ok:
		matched += 1
	elif drift_at < 0.0:
		drift_at = world.time
		print("ORDERFEED drift at t=%.1f (tick %d): the replay stopped matching the battle as played" % [world.time, world.battle_ticks])
	if not ok or summed % 15 == 1:
		_write_verify(world, false)


## verify.json beside the replay's recording, which the viewer reads to say
## whether what it shows is still the battle as it was played.
func _write_verify(world: World, finished: bool) -> void:
	if not world.recording:
		return
	var f := FileAccess.open(world.recording.folder.path_join("verify.json"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"checked": summed, "matched": matched, "drift_at": drift_at, "of": sums.size(), "done": finished}))


func _late(world: World) -> void:
	while next_own < own.size() and int(own[next_own][0]) <= world.battle_ticks:
		_give(world, int(own[next_own][1]), own[next_own][2])
		next_own += 1


func _give(world: World, peer: int, d: Dictionary) -> void:
	match String(d.get("t", "")):
		"@pilot":
			world.pilot.take_input(peer, int(d.eid), d.data)
		"@ping":
			world.coop.take_ping(peer, String(d.kind), d.pos, int(d.eid))
		"@joined":
			Net.players[peer] = (d.get("player", {}) as Dictionary).duplicate(true)
			world.player_joined(peer, int(d.team), String(d.name), int(d.get("reclaim", 0)))
		"@left":
			Net.players.erase(peer)
			world.player_left(peer, int(d.team), String(d.name))
		"@rejoined":
			Net.players[peer] = (d.get("player", {}) as Dictionary).duplicate(true)
			world.player_rejoined(peer, int(d.old), int(d.team), String(d.name))
		"@name":
			BotView.name_side(world, int(d.side), String(d.name))
		_:
			world.execute_cmd(peer, d)


## The battle has been played to where it ended: its recording finished, and
## (a process started to make it) the game quits.
func _finish(world: World) -> void:
	done = true
	print("ORDERFEED done t=%.1f ticks=%d orders=%d fingerprints=%d/%d drift=%s" % [world.time, world.battle_ticks, next + next_own, matched, summed, "never" if drift_at < 0.0 else "%.1f" % drift_at])
	_write_verify(world, true)
	if world.recording:
		world.recording.flush(true)
	if main.args.has("check-replay"):
		_report_check()
	if DisplayServer.get_name() == "headless":
		TestRun.quit(get_tree())


func _check(world: World) -> void:
	var key := roundi(world.time * 30.0)
	if checkpoints.has(key):
		_compare(world, checkpoints[key])
		checkpoints.erase(key)
	if world.time >= last_time + 0.01 or world.winner >= 0:
		_report_check()
		TestRun.quit(get_tree())


func _report_check() -> void:
	if last_time < 0.0:
		return
	print("ORDERFEED done checkpoints=%d diverged_at=%s orders_given=%d/%d fingerprints=%d/%d drift=%s" % [checked, "never" if diverged < 0 else "%.1f" % diverged, next + next_own, orders.size() + own.size(),
		matched, summed, "never" if drift_at < 0.0 else "%.1f" % drift_at])
	last_time = -1.0
	checkpoints.clear()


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
