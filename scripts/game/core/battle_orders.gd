class_name BattleOrders
extends RefCounted
## A battle kept as what the players did, StarCraft's way: the battle is
## deterministic, so its set-up (the start settings: seed, map, sides, who
## played) plus every input a person gave, at the tick it reached the host,
## plays the whole battle again exactly (OrderFeed). The AI commanders and
## every soldier's and crew's own drills follow from the seed, so they aren't
## kept. A battle's orders take kilobytes where a recording of what everything
## did takes hundreds of megabytes.
##
## The file (.flr, JSON lines): a header, then [tick, peer, kind, input] a line
## ([tick, peer, "@pilot", eid, ticks in base64, own] for a player's hands),
## tick being the battle ticks done when the input came (it's given again at
## the start of the next), input its dictionary as var_to_bytes has it, in
## base64 (exactly as it was given: JSON keeps neither a float's last digits
## nor which numbers were whole), or, for the file's own notes (@dt, @idle,
## @name, @end), plain JSON. Inputs are orders as World.execute_cmd takes them,
## or, beginning with "@", what reaches the battle some other way:
##   @dt       the battle's speed changed: every tick from here covers dt seconds
##   @idle     ticks the host ran before the battle began (held for its player to load)
##   @pilot    a player's hands on a vehicle or his commander (Pilot.take_input)
##   @ping     a player marked a spot, which an AI ally answers (CoCommand)
##   @joined / @left / @rejoined   a player came or went (World.player_joined)
##   @sum      the battle's fingerprint every 2 s (fingerprint): a replay checks
##             itself against it as it plays, and says if it ever stops matching
##   @at       how far the battle had got (every few seconds: the replay of a
##             game closed outright, which wrote no @end, runs to the last)
##   @name     a program commanding a side gave its name (the bot API)
##   @end      the battle is over (winner) or was left at this tick

const FORMAT := 2
const EXTENSION := "flr"
## How often a battle notes how far it's got (ticks), when nothing else came.
const AT_EVERY := 150
## How often the battle's fingerprint is kept (ticks: every 2 s at normal speed).
const SUM_EVERY := 60

var file: FileAccess
var path := ""
## The battle's key online (key_of its header): the player's service record
## names its battle's orders by it, and the matchmaker keeps them under it.
var key := ""
var _dt := World.SIMULATION_STEP
var _idle := 0
var _began := false
var _ended := false


## Opens the battle's orders file and writes its header. `extra` goes into the
## header too (the bot API's side names, the command line a benchmark battle
## was started with).
static func open(world: World, to: String, extra := {}) -> BattleOrders:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var f := FileAccess.open(to, FileAccess.WRITE)
	if f == null:
		push_warning("Could not write the battle's orders to " + to)
		return null
	var o := BattleOrders.new()
	o.file = f
	o.path = to
	var head := {"frontline_orders": FORMAT, "version": Updater.version, "protocol": Net.NET_VERSION,
		"commit": commit(), "native": ClassDB.class_exists("PerceptionSearch"), "platform": OS.get_name(),
		"physics_hz": Engine.physics_ticks_per_second, "child": LocalServer.child,
		"name": String(world.settings.get("name", "")), "date": Time.get_datetime_string_from_system(true),
		"settings": Marshalls.raw_to_base64(var_to_bytes(world.settings))}
	head.merge(extra)
	var line := JSON.stringify(head, "", false, true)
	o.key = key_of(line)
	f.store_line(line)
	f.flush()
	return o


## A battle's key: the first 32 hex digits of its header line's SHA-256, as
## the matchmaker works it out from the file (orders.js). Every player's copy
## of a battle has the same header, so the same key.
static func key_of(head_line: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(head_line.to_utf8_buffer())
	return ctx.finish().hex_encode().left(32)


## The commit this copy of the game was built from, when the build says (a
## release stamps it into the project settings).
static func commit() -> String:
	return String(ProjectSettings.get_setting("application/config/commit", ""))


## Called by the host every tick it runs, before the tick: notes ticks held
## before the battle began, and the battle's speed whenever it changes.
func tick(world: World, dt: float, held: bool) -> void:
	if held:
		_idle += 1
		return
	if not _began:
		_began = true
		if _idle > 0:
			_note(0, {"t": "@idle", "n": _idle, "dt": dt})
	if world.battle_ticks % SUM_EVERY == 0 and world.battle_ticks > 0:
		# (before the tick, after the inputs that came since the last: where
		# OrderFeed, having given them again, takes its own to compare)
		_note(world.battle_ticks, {"t": "@sum", "h": fingerprint(world)})
	if dt != _dt:
		_dt = dt
		_note(world.battle_ticks, {"t": "@dt", "dt": dt})
	elif world.battle_ticks % AT_EVERY == 0 and world.battle_ticks > 0:
		# (a game closed outright writes no @end: the replay runs to here)
		_note(world.battle_ticks, {"t": "@at"})


## An input from `peer`, at the current tick.
func input(world: World, peer: int, d: Dictionary) -> void:
	if _ended:
		return
	var kind := String(d.get("t", ""))
	if kind == "@name":
		_note(world.battle_ticks, d)
	elif kind == "@pilot":
		# (thirty a second while he flies: kept short, [tick, peer, "@pilot", eid, ticks, own])
		file.store_line(JSON.stringify([world.battle_ticks, peer, kind, int(d.eid), Marshalls.raw_to_base64(d.data), 1 if d.get("own", false) else 0]))
		file.flush()
	else:
		file.store_line(JSON.stringify([world.battle_ticks, peer, kind, Marshalls.raw_to_base64(var_to_bytes(d))]))
		file.flush()


func end(world: World, winner: int) -> void:
	if _ended:
		return
	_note(world.battle_ticks, {"t": "@end", "winner": winner, "time": world.time})
	_ended = true
	file.close()


func _note(at: int, d: Dictionary) -> void:
	# (full precision: a tick a hair shorter is a different battle a minute later)
	file.store_line(JSON.stringify([at, 0, String(d.t), d], "", false, true))
	file.flush()


## A line of the file as [tick, peer, input], or [] (format 1, a benchmark's
## orders before BattleOrders: [tick, peer, input] in JSON.from_native's form).
static func parse_line(line: String) -> Array:
	var o: Variant = JSON.parse_string(line)
	if not o is Array:
		return []
	var a: Array = o
	if a.size() == 6 and String(a[2]) == "@pilot":
		return [int(a[0]), int(a[1]), {"t": "@pilot", "eid": int(a[3]), "data": Marshalls.base64_to_raw(String(a[4])), "own": int(a[5]) == 1}]
	if a.size() == 4 and a[3] is String:
		var d: Variant = bytes_to_var(Marshalls.base64_to_raw(String(a[3])))
		return [int(a[0]), int(a[1]), d] if d is Dictionary else []
	if a.size() == 4 and a[3] is Dictionary:
		return [int(a[0]), int(a[1]), a[3]]
	if a.size() == 3:
		var old: Variant = JSON.to_native(a)
		if old is Array and old[2] is Dictionary:
			return [int(old[0]), int(old[1]), old[2]]
	return []


## Where a battle's orders go: beside its recording when it has one, else
## user://replays/<when>.flr.
static func path_for(world: World) -> String:
	if world.recording and not world.recording.folder.is_empty():
		return world.recording.folder.path_join("orders." + EXTENSION)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	return "user://replays/%s-%d.%s" % [stamp, Time.get_ticks_usec() % 100000, EXTENSION]


## Every soldier's and vehicle's state as the players are sent it (where each
## is, which way he faces, his health, what he's doing), the battle's random
## draws and its clock, folded into one number. Two battles with the same
## fingerprint at a tick are, as far as anyone can see, the same battle.
static func fingerprint(world: World) -> int:
	var live: Array = []
	for e: Entity in world.soldiers + world.vehicles:
		if not e.gone:
			live.append(e)
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for packet: PackedByteArray in world._build_snapshot(live, -1):
		ctx.update(packet)
	var tail := PackedByteArray()
	tail.resize(24)
	tail.encode_s64(0, world.rng.state)
	tail.encode_s64(8, live.size())
	tail.encode_double(16, world.time)
	ctx.update(tail)
	# (the first 6 bytes: exact as a JSON number, and a chance in 2^48 that two battles share one)
	return ctx.finish().decode_u64(0) & 0xFFFFFFFFFFFF


## The whole file, compressed, for the players to take home (World.declare_winner).
func packed() -> PackedByteArray:
	var raw := FileAccess.get_file_as_bytes(path)
	var out := PackedByteArray()
	out.resize(8)
	out.encode_u64(0, raw.size())
	out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## (a player's computer) The battle's orders, sent by its host at the end:
## kept with this player's replays.
static func keep(data: Variant) -> void:
	if LocalServer.relaying:
		return  # (hosting: the battle's own process already kept them, in the same folder)
	if not data is PackedByteArray or (data as PackedByteArray).size() < 8:
		return
	var size := (data as PackedByteArray).decode_u64(0)
	if size <= 0 or size > 64 * 1024 * 1024:
		return
	var raw := (data as PackedByteArray).slice(8).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size or not raw.get_string_from_utf8().begins_with("{\"frontline_orders\""):
		return
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_")
	DirAccess.make_dir_recursive_absolute("user://replays")
	var f := FileAccess.open("user://replays/%s.%s" % [stamp, EXTENSION], FileAccess.WRITE)
	if f:
		f.store_buffer(raw)


## A file's header, or {} when it isn't a battle's orders.
static func read_head(file_path: String) -> Dictionary:
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return {}
	var head: Variant = JSON.parse_string(f.get_line())
	if not head is Dictionary or not (head as Dictionary).has("frontline_orders"):
		return {}
	return head


## Whether this copy of the game plays a battle recorded by `head` exactly:
## the same version (and, in a build that knows its commit, the same commit),
## and the native extension present or absent alike (it does the battle's
## sums, and the script fallback rounds differently).
static func plays_exactly(head: Dictionary) -> bool:
	if String(head.get("version", "")) != Updater.version:
		return false
	var theirs := String(head.get("commit", ""))
	if not theirs.is_empty() and not commit().is_empty() and theirs != commit():
		return false
	return not head.has("native") or bool(head.native) == ClassDB.class_exists("PerceptionSearch")
