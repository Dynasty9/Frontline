class_name CoopPuppets
extends RefCounted
## Made-up co-commanders, for testing the co-command interface: --coop-demo
## (made-up teammates, drawn as if they'd sent it) and --bot-presence (a test
## client sending made-up presence for real). CoCommand ticks this while it
## has any.

var coop: CoCommand
var world: World
## [peer, home, heading, phase] per made-up commander
var list: Array = []
var bot := false
var _pinged := {}


func _init(owner: CoCommand) -> void:
	coop = owner
	world = owner.world


## --coop-demo=N: N made-up commanders on your side, each with a squad of his
## own, looking about near you, lining things up and pinging. For screenshots
## and for trying the interface alone. (Host only: they're given real squads.)
func start_demo(n: int) -> void:
	if not world.srv or world.local_team < 0 or world.cam == null:
		return
	var names := ["Rook", "Viper", "Kestrel", "Nomad"]
	var t := world.local_team
	var fob: Structure = null
	for s in world.structures:
		if s.skind == StructureKind.FOB and s.team == t:
			fob = s
			break
	var home := world.cam.focus_pos
	var fwd := Vector3.FORWARD if t == 0 else Vector3.BACK
	for i in clampi(n, 1, 4):
		var id := 9001 + i
		Net.players[id] = {"name": names[i], "team": t, "col": i + 1}
		var side := fwd.cross(Vector3.UP) * (34.0 if i % 2 == 0 else -34.0) * (1 + i / 2)
		var spot := home + side + fwd * 14.0
		if fob:
			world.rules.spawn_squad("rifle_squad" if t == 0 else "fighter_cell", t, id, fob.position + side * 0.5 + fwd * 8.0, spot + fwd * 6.0)
		list.append([id, spot, world.cam.yaw, i * 7.3])


## --bot-presence (a client, usually headless): this game's presence is made
## up the way --coop-demo's is and really sent, to test the whole path.
func start_bot() -> void:
	bot = true
	list = [[world.local_peer, Vector3.INF, 0.0, 3.1]]


func tick() -> void:
	if bot:
		var pp: Array = list[0]
		if pp[1] == Vector3.INF:
			# looking out from our own FOB
			for s in world.structures:
				if s.skind == StructureKind.FOB and s.team == world.local_team:
					var fwd := Vector3.FORWARD if s.team == 0 else Vector3.BACK
					pp[1] = s.position + fwd * 26.0
					pp[2] = 0.0 if s.team == 0 else PI
					break
		if pp[1] == Vector3.INF:
			return
		_pings(0, true)
		return
	for i in list.size():
		var p := presence(i)
		var old: CoCommand.Presence = coop.peers.get(p.peer)
		if old:
			p.s_cur = old.s_cur
			p.s_focus = old.s_focus
			p.s_quad = old.s_quad
			p.s_a = old.s_a
			p.s_b = old.s_b
		else:
			coop._snap(p)
		p.rx = Time.get_ticks_msec()
		coop.peers[p.peer] = p
		_pings(i, false)


## A made-up commander at time t: his view drifts about the ground he's
## watching, his cursor wanders over it, and every so often he lines
## something up (a trench line, a fire mission, an assault).
func presence(i: int) -> CoCommand.Presence:
	var pp: Array = list[i]
	var p := CoCommand.Presence.new()
	p.peer = int(pp[0])
	var home: Vector3 = pp[1]
	var heading: float = pp[2]
	var t := _time() + float(pp[3])
	var fwd := Defs.dir_of(heading)
	var right := fwd.cross(Vector3.UP).normalized()
	p.focus = home + right * sin(t * 0.11) * 10.0 + fwd * cos(t * 0.08) * 6.0
	p.yaw = heading + sin(t * 0.05) * 0.25
	p.dist = 58.0
	p.quad = view_quad(p.focus, p.yaw, p.dist, 0.0)
	p.cur = p.focus + right * sin(t * 0.7) * 11.0 + fwd * (cos(t * 0.53) * 7.0 + 4.0)
	p.cur_on = true
	for sq: Variant in (world.squads.values() if world.srv else []):
		if sq.owner == p.peer:
			p.sq.append(sq.sid)
	if p.sq.is_empty():
		for s in world.soldiers:
			if s.owner_peer == p.peer and s.sid != 0 and not s.sid in p.sq:
				p.sq.append(s.sid)
	var ph := fmod(t, 24.0)
	if ph > 6.0 and ph < 11.0:
		p.mode = CoCommand.Mode.PLACE
		p.kind = "trench"
		p.a = p.cur
		p.b = p.cur - right * 16.0
		p.drag = true
		p.ryaw = heading
	elif ph > 11.0 and ph < 16.0:
		var sups := Defs.supports_for(maxi(0, world.team_of_peer(p.peer)))
		p.mode = CoCommand.Mode.SUPPORT
		p.kind = "artillery" if "artillery" in sups else (String(sups[0]) if not sups.is_empty() else "")
		p.a = p.cur
		p.b = p.a + fwd * 10.0
	elif ph > 16.0 and ph < 20.0:
		# dragging an assault out: pressed back there, the cursor setting the facing
		p.mode = CoCommand.Mode.ORDER
		p.kind = "assault"
		p.a = p.cur - fwd * 9.0
		p.b = p.cur
		p.drag = true
	elif ph > 20.0:
		p.mode = CoCommand.Mode.ARMED
		p.kind = "defend"
		p.a = p.cur
	p.idle = 0
	return p


func _time() -> float:
	return Time.get_ticks_msec() / 1000.0 if bot else world.time


## Each made-up commander pings now and then: an enemy he can see (or a spot
## ahead), a danger area, his way forward.
func _pings(i: int, send: bool) -> void:
	var pp: Array = list[i]
	var t := _time() + float(pp[3])
	var slot := int(t / 8.0)
	var key := "%d:%d" % [int(pp[0]), slot]
	if _pinged.has(key) or fmod(t, 8.0) < 2.5:
		return
	_pinged[key] = true
	var home: Vector3 = pp[1]
	var fwd := Defs.dir_of(float(pp[2]))
	var right := fwd.cross(Vector3.UP).normalized()
	var kinds := ["enemy", "sketch", "danger", "omw", "attack", "defend", "help"]
	var kind: String = kinds[(slot + i) % kinds.size()]
	var pos := home + fwd * 40.0 + right * sin(t) * 15.0
	var eid := 0
	if kind == "sketch":
		# a hooking axis of advance, out round a flank and in
		var bend := 1.0 if i % 2 == 0 else -1.0
		var line := PackedVector3Array()
		for k in 12:
			var f := k / 11.0
			line.append(home + fwd * (6.0 + f * 46.0) + right * bend * sin(f * PI) * 16.0)
		if send:
			coop.sketch(line)
		else:
			coop._add_sketch(int(pp[0]), CoCommand._flat2(line))
		# and what he has committed lately
		if world.srv and not send:
			coop.deed(int(pp[0]), "Called in 155 mm Artillery" if i % 2 == 1 else "Laid 6 × Trench", home + fwd * 30.0, i % 2 == 1)
		return
	if kind == "enemy":
		var best := 1e9
		for e in world.soldiers:
			if e.team >= 0 and e.team != world.local_team and e.life == Soldier.Life.ALIVE and e.seen_by_local():
				var d := Defs.flat(e.position - home).length()
				if d < best:
					best = d
					eid = e.eid
					pos = e.position
		if eid == 0:
			kind = "look"
	if send:
		coop.ping(kind, pos, eid)
	else:
		coop._add_ping(int(pp[0]), kind, pos, eid)


## The patch of ground a 16:9 screen shows from an RTS camera set this way
## (a made-up commander's view; real ones send their own).
static func view_quad(focus: Vector3, yaw: float, dist: float, tilt: float) -> PackedVector3Array:
	var pitch := deg_to_rad(RtsCamera.pitch_for(dist, tilt))
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var eye := focus + basis * Vector3(0, 0, dist)
	var fov := deg_to_rad(clampf(float(Settings.get_v("fov")), 35.0, 75.0))
	var th := tan(fov * 0.5)
	var tw := th * 16.0 / 9.0
	var out := PackedVector3Array()
	for uv: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var d := (basis * Vector3(uv.x * tw, uv.y * th, -1.0)).normalized()
		d.y = minf(d.y, -RtsCamera.MIN_RAY_DIP)
		var k := -eye.y / d.y
		out.append(Vector3(eye.x + d.x * k, 0.0, eye.z + d.z * k))
	return out
