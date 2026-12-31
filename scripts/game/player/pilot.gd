class_name Pilot
extends Node
## Players at vehicles' controls.
##
## A player takes one of his side's vehicles and drives, flies or steers it
## himself (the "pilot" order; "unpilot" hands it back to its crew). The host
## still moves it, as it moves everything: his computer sends what his hands
## are doing, thirty times a second, each tick numbered, and the host flies
## those ticks in turn (`PilotControls.tick`).
##
## So that the vehicle answers at once whatever the line is like, his own
## computer flies the same ticks itself as he makes them (`PilotDrive`, the
## same code). The host sends back where it had her after each tick it flew;
## his computer puts her there and flies again the ticks the host hasn't got
## to yet. When the two agree, as they do unless she ran into something only
## the host knows about, nothing shows. When they don't, the difference is
## eased out over a moment rather than snapped.
##
## Shooting is the host's alone: the triggers are sent, and the host fires.
##
## A player's commander is in his hands the same way (the "drop" order: one
## soldier a player, come down by parachute as the paratroopers do:
## `CommanderBody`, `Paradrop`). His hands
## reach the host over the same channel, as the same `PilotInput`, and the
## host walks and fights him with the latest it has heard. His own computer
## does not run ahead for him as it does for a vehicle: the player's look is
## his own and immediate, and the man follows the host's word. On foot beside
## a vehicle of his side he can climb in and take its controls ("pilot"), and
## handing it back puts him on the ground beside it, still in hand.

const CHANNEL := 5
const RESEND := 3  # each packet carries this many of the latest ticks, against loss
const QUEUE_MOST := 45  # ticks waiting to be flown before the oldest are dropped (a hitch of a second and a half)
const HISTORY_MOST := 90

## What the weapons report to the pilot's sights (`telemetry`), in this order.
const TELE := ["cannon", "mg", "atgm", "atgm_ready", "sam", "sam_ready", "rockets", "smoke", "arty", "hp", "lock"]

var world: World
var seats := {}  # (host) peer -> the Vehicle he has
var vehicle: Vehicle  # (this computer) what the player here is flying
var controls := PilotInput.new()  # (this computer) his hands, as PilotView reads them
var view: PilotView
var bodies := {}  # (host) peer -> his commander on the field, in his hands or not
var body: Soldier  # (this computer) the commander in the hands of the player here
var cview: CommanderView
var corrections := 0  # (pilot's computer) how often the host put her somewhere else
var worst_correction := 0.0  # and the furthest (m)
var _seq := 0
var _history: Array[PilotInput] = []
var _dt := World.SIMULATION_STEP
var _last := {}  # (host) peer -> the last tick queued from him
var _held := {}  # (host) peer -> controls held for him tick after tick (`hold`)
var _tele := PackedFloat32Array()
var _clock := 0.0  # (pilot's computer) battle time not yet made into ticks
var _clock_at := 0.0
var _lost_at := {}  # (host) peer -> when his last commander was lost
## (host) What each player picked in the barracks (Loadout), by peer.
var kits := {}
const DOORSTEP := 1.7  # how far out from the wall of a Barracks a player's man starts (m)
var lost_here := -INF  # (this computer) when the player here lost his last one
var wait_s := CommanderBody.COOLDOWN  # (host) how long he waits for another (a mission may say)
var _aloft := {}  # (host) peer -> his commander is in the air or still in his harness
var _body_tele := PackedFloat32Array()
var _tele_tick := 0


func _ready() -> void:
	if world.has_view and not world.settings.get("replay", false):
		view = PilotView.new()
		view.name = "View"
		view.pilot = self
		view.world = world
		add_child(view)
		cview = CommanderView.new()
		cview.name = "CommanderView"
		cview.pilot = self
		cview.world = world
		add_child(cview)


# --- the host ----------------------------------------------------------------------------

## `peer` takes `v`'s controls. False if he can't have them: someone else
## has, or it's a wreck in the making, or hanging under a helicopter.
func take(peer: int, v: Vehicle) -> bool:
	if not world.srv or v.gone or v.piloted or v.slung_by != null or v.crashing != 0:
		return false
	# with his commander in hand it's the commander who takes them: on his
	# feet, near enough to climb in
	var s := in_hand(peer)
	if s != null and (s.chute >= 0.0 or s.chute_cut > 0.0 or s.life != Soldier.Life.ALIVE or s.flinging or v.hull_gap(s.position) > CommanderBody.REACH):
		return false
	leave(peer)
	seats[peer] = v
	_last.erase(peer)
	v.piloted = true
	v.pilot_peer = peer
	v.pilot_queue.clear()
	v.pilot_in = PilotInput.new()
	v.pilot_in.aim_yaw = v.rotation.y + v.turret_yaw
	v.pilot_in.buttons = PilotInput.HOVER
	v.pilot_lock = null
	v.pilot_controls.reset()
	# whatever the crew were about is dropped: the route, the target, the plan
	v.path = PackedVector3Array()
	v.path_i = 0
	v.target = null
	v.forced_target = null
	v.fire_queue.clear()
	v.brain_state = ""
	world.push_props(v, {"pilot": peer})
	world.stat("pilot_take")
	if s != null:
		# he's inside her now, at the controls: in nobody's seat in the back
		s._release_all()
		s.riding = v
		s.hide_in("vehicle", 9999.0, null)
		v.rider = s
		world.stat("commander_boarded")
	seat_changed(v)
	return true


## `peer` lets go of whatever he has, and its crew take over where it is.
func leave(peer: int) -> void:
	var v: Vehicle = seats.get(peer)
	seats.erase(peer)
	_last.erase(peer)
	_held.erase(peer)
	if not is_instance_valid(v):
		return
	v.piloted = false
	v.pilot_peer = 0
	v.pilot_queue.clear()
	v.pilot_lock = null
	if not v.gone:
		world.push_props(v, {"pilot": 0})
		world.stat("pilot_leave")
	_step_out(peer, v)
	seat_changed(v)


## His commander, if it was he at her controls, gets out beside her and is in
## the player's hands again on his feet. From a helicopter in the air he jumps
## (under a canopy, high enough). A vehicle that is going down keeps him: its
## wreck throws him out with whoever else was aboard.
func _step_out(peer: int, v: Vehicle) -> void:
	var s: Soldier = bodies.get(peer)
	if not is_instance_valid(s) or s.gone or s.riding != v or s.life != Soldier.Life.HIDDEN:
		return
	if v.gone or v.hp <= 0.0 or v.crashing != 0:
		return
	v.rider = null
	s.riding = null
	var height := v.position.y - world.ground_y(v.position)
	var beside := v.position + Basis(Vector3.UP, v.rotation.y) * Vector3(v._hull_size().x * 0.5 + 1.2, 0.0, 0.0)
	if v.is_boat():
		var shore := v.carrier.shore_near()
		beside = shore if shore != Vector3.INF else v.position
	s.unhide(beside)
	s.rotation.y = v.rotation.y
	s.ctl_in = null
	s.ctl_starve = 0.0
	if v.is_air() and height > CommanderBody.BAIL_HEIGHT:
		# out of her door as a paratrooper leaves his aircraft's (Paradrop.fall
		# flies him from here): going as she was, to come down under where he jumped
		s.position = v.position - Vector3(0.0, 1.5, 0.0)
		s.chute = 0.0
		s.chute_v = v.velocity
		s.chute_land = Paradrop.clear_spot(world, s.position, false)
		world.stat("commander_bailed")
	world.stat("commander_alighted")


## Whether `peer` may hand back what he has now: not a boat with his
## commander aboard and no bank near enough for him to step off onto.
func can_leave(peer: int) -> bool:
	var v: Vehicle = seats.get(peer)
	var s: Soldier = bodies.get(peer)
	if not is_instance_valid(v) or not is_instance_valid(s) or s.riding != v:
		return true
	return not v.is_boat() or v.carrier.shore_near() != Vector3.INF


# --- the host: commanders ----------------------------------------------------------------

## `peer`'s commander on the field, alive (in his hands or left to himself), or null.
func commander_of(peer: int) -> Soldier:
	var s: Soldier = bodies.get(peer)
	if not is_instance_valid(s) or s.gone:
		return null
	return s


## `peer`'s commander if he has him in hand.
func in_hand(peer: int) -> Soldier:
	var s := commander_of(peer)
	return s if s != null and s.ctl_peer == peer else null


## How long before `peer` can drop another commander (s; 0: now).
func cooldown(peer: int) -> float:
	return maxf(0.0, float(_lost_at.get(peer, -INF)) + wait_s - world.time)


## What `peer`'s soldier takes with him: what he picked in the barracks, or
## what he's issued.
func kit_of(peer: int) -> PackedInt32Array:
	return kits.get(peer, Loadout.issued())


## Can `team`'s player walk out of `st`: his own Barracks, built and standing.
static func can_leave_by(st: Structure, team: int) -> bool:
	return st != null and not st.gone and st.skind == StructureKind.BARRACKS and st.team == team and st.built


## The step outside the door of the Barracks `st`, and the way it faces.
static func doorstep(st: Structure) -> Vector3:
	return st.global_transform * Vector3(-maxf(st.size.x, st.size.z) * 0.15, 0.0, -st.size.z * 0.5 - DOORSTEP)


## `peer`'s commander comes out of the door of the Barracks `st`, on foot.
func walk_out(peer: int, st: Structure) -> bool:
	if not world.srv or not can_leave_by(st, world.team_of_peer(peer)):
		return false
	var wait := cooldown(peer)
	if wait > 0.0 and commander_of(peer) == null:
		world.send_msg_to(peer, "alert", "Your commander can drop again in %d s." % ceili(wait))
		return false
	var at := world.nav.nearest_walkable(doorstep(st))
	at.y = world.ground_y(at)
	return deploy(peer, at, Defs.yaw_of(-st.global_transform.basis.z))


## The "drop" order: `peer`'s commander comes down by parachute over `pos`.
## With one on the field already the player goes back into him instead. False
## if nobody dropped: he has one, the last was lost too lately, or `pos` is
## off the map or in deep water.
func drop(peer: int, pos: Vector3) -> bool:
	if not world.srv:
		return false
	var team := world.team_of_peer(peer)
	if OS.has_environment("FL_DEBUG_PILOT"):
		print("PILOT drop asked by %d (team %d) at %s: has one %s, wait %.0f s" % [peer, team, pos.snapped(Vector3.ONE * 0.1), commander_of(peer) != null, cooldown(peer)])
	if not team in [0, 1]:
		return false
	var have := commander_of(peer)
	if have != null:
		if have.ctl_peer != peer and have.life == Soldier.Life.ALIVE:
			_take_body(peer, have)
		return false
	var wait := cooldown(peer)
	if wait > 0.0:
		world.send_msg_to(peer, "alert", "Your commander can drop again in %d s." % ceili(wait))
		return false
	var edge := MapDims.HALF - 8.0
	if absf(pos.x) > edge or absf(pos.z) > edge:
		world.send_msg_to(peer, "alert", "Can't drop there: off the map.")
		return false
	if world.water != null and world.water.too_deep(pos):
		world.send_msg_to(peer, "alert", "Can't drop there: deep water.")
		return false
	var pl: Variant = Net.players.get(peer)
	var who := String(pl.get("name", "")) if pl is Dictionary else ""
	# He jumps as the paratroopers do, from their height (Paradrop.fall flies
	# him down), with no aircraft to throw him forward: straight out over the
	# point upwind of the spot from which the wind alone sets him down on it,
	# as a jumpmaster picks his release point.
	var alt := float(Defs.PARA.alt)
	var land := Paradrop.clear_spot(world, pos, false)
	var out := land - Paradrop.wind_carry(alt)
	out.x = clampf(out.x, -edge, edge)
	out.z = clampf(out.z, -edge, edge)
	out.y = maxf(world.ground_y(out), world.ground_y(land)) + alt
	var s: Soldier = world.spawn("soldier", {"utype": "commander" if team == 0 else "r_commander", "team": team, "owner": peer,
		"pos": out, "yaw": 0.0 if team == 0 else PI, "kit": kit_of(peer),
		"name": who if not who in ["", "Commander"] else world.rules.random_name(team), "chute": true})
	s.chute_v = Vector3.ZERO
	s.chute_land = land
	bodies[peer] = s
	_take_body(peer, s)
	world.stat("commander_drop")
	return true


## Puts `peer`'s commander straight on the ground at `pos`, looking along `yaw`,
## in the player's hands (a mission's drop into its own trench). One already on
## the field is taken up again where he stands.
func deploy(peer: int, pos: Vector3, yaw: float) -> bool:
	if not world.srv:
		return false
	var have := commander_of(peer)
	if have != null:
		if have.ctl_peer != peer and have.life == Soldier.Life.ALIVE:
			_take_body(peer, have)
		return false
	var team := world.team_of_peer(peer)
	if not team in [0, 1] or cooldown(peer) > 0.0:
		return false
	var pl: Variant = Net.players.get(peer)
	var who := String(pl.get("name", "")) if pl is Dictionary else ""
	var s: Soldier = world.spawn("soldier", {"utype": "commander" if team == 0 else "r_commander", "team": team, "owner": peer,
		"pos": pos, "yaw": yaw, "kit": kit_of(peer), "name": who if not who in ["", "Commander"] else world.rules.random_name(team)})
	s.hold_pos = s.position
	s.hold_face = Defs.dir_of(yaw)
	bodies[peer] = s
	_take_body(peer, s)
	world.stat("commander_deploy")
	return true


## The player's hands on his commander: whatever the man was about is dropped.
func _take_body(peer: int, s: Soldier) -> void:
	s._release_all()
	s.stop_moving()
	s._clear_cover()
	s.target = null
	s.ctl_peer = peer
	s.ctl_in = null
	s.ctl_starve = 0.0
	_last.erase(peer)
	world.push_props(s, {"ctl": peer})
	body_changed(s)


## The "unpilot" order with no vehicle: the player's hands come off his
## commander, who holds where he stands under his own head until the player
## comes back to him (the "drop" order again).
func free_body(peer: int) -> void:
	var s := in_hand(peer)
	if s == null or s.life == Soldier.Life.HIDDEN:
		return
	_held.erase(peer)
	s.ctl_peer = 0
	Sidearm.wanted(s, false)
	s.stop_moving()
	s.hold_pos = s.position
	s.hold_face = Defs.dir_of(s.rotation.y)
	s.think_t = 0.0
	world.push_props(s, {"ctl": 0})
	body_changed(s)
	world.stat("commander_left")


## A player has gone: his vehicle goes back to its crew and his commander to
## his own devices.
func peer_left(peer: int) -> void:
	leave(peer)
	free_body(peer)
	bodies.erase(peer)
	_aloft.erase(peer)


## Each tick: a commander killed, down or taken is lost to his player (who
## may drop another when the wait is up); a test's held controls are his hands.
func _bodies_tick() -> void:
	_tele_tick += 1
	for peer: int in bodies.keys():
		var s: Soldier = bodies[peer]
		var lives := is_instance_valid(s) and not s.gone and (s.life == Soldier.Life.ALIVE or (s.life == Soldier.Life.HIDDEN and s.riding != null))
		if not lives:
			bodies.erase(peer)
			_lost_at[peer] = world.time
			_held.erase(peer)
			_aloft.erase(peer)
			world.stat("commander_lost")
			if is_instance_valid(s) and not s.gone:
				s.ctl_peer = 0
				world.push_props(s, {"ctl": 0})
				body_changed(s)
			world.send_msg_to(peer, "alert", "Your commander is down. Another can drop in %d s." % int(wait_s))
			continue
		if s.chute >= 0.0 or s.chute_cut > 0.0:
			# out of his harness he stays where he came down (a paratrooper
			# goes to his place in his squad then: he has none)
			s.hold_pos = Vector3(s.position.x, world.ground_y(s.position), s.position.z)
			s.hold_face = Defs.dir_of(s.rotation.y)
			_aloft[peer] = true
		elif _aloft.erase(peer):
			s.stop_moving()
			world.stat("commander_landed")
		if s.ctl_peer != peer:
			continue
		if _held.has(peer) and not seats.has(peer):
			s.ctl_in = (_held[peer] as PilotInput).copy()
			s.ctl_starve = 0.0
		if _tele_tick % 3 == 0 or s.ctl_news:
			# (a hit is told the tick it lands: a mark on the glass a tenth of a
			# second late is a mark for some other round)
			s.ctl_news = false
			if peer == world.local_peer:
				_body_tele = _kit(s)
			elif peer > 0 and peer in world.ready_peers:
				_rpc_body.rpc_id(peer, s.eid, _kit(s))


## What a commander's player can't see from where he sits: his rounds, his
## grenades, how far through a reload he is, how whole he is.
const BODY_TELE := ["hp", "mag", "reserve", "frags", "reload", "hits", "kills", "hurt_x", "hurt_z", "heads", "load", "side", "frag"]

func _kit(s: Soldier) -> PackedFloat32Array:
	var w := s.cur_weapon()
	var t := PackedFloat32Array()
	t.resize(BODY_TELE.size())
	t[0] = s.health_frac()
	t[1] = s.mag
	t[2] = s.reserve
	t[3] = s.frags
	t[4] = 1.0 - clampf(s.reload_t / RifleReload.time(w, s.mag <= 0), 0.0, 1.0) if s.reload_t > 0.0 else 1.0
	if s.load_step != ShellLoad.Step.NONE:
		t[4] = clampf(1.0 - s.reload_t / float(ShellLoad.TIME[s.load_step]), 0.0, 0.99)
	t[10] = s.load_step
	t[11] = 1.0 if s.side_out else 0.0
	t[12] = s.ctl_frag.step if s.ctl_frag != null else 0
	# (counts: his player's glass marks each new one; the way the last round
	# that hit him came, for the arrow at the edge of it)
	t[5] = s.ctl_hits
	t[6] = s.ctl_kills
	t[7] = s._hit_dir.x
	t[8] = s._hit_dir.z
	t[9] = s.ctl_heads
	return t


## Each tick: a seat whose vehicle is lost is given up.
func host_tick() -> void:
	if not bodies.is_empty():
		_bodies_tick()
	if seats.is_empty():
		return
	for peer: int in seats.keys():
		var v: Vehicle = seats[peer]
		if not is_instance_valid(v) or v.gone or v.crashing != 0 or v.hp <= 0.0 or v.slung_by != null:
			leave(peer)
		elif _held.has(peer):
			var inp: PilotInput = (_held[peer] as PilotInput).copy()
			inp.seq = (v.pilot_in.seq + 1) & 0xFFFF
			v.pilot_queue.clear()
			feed(v, inp)


## Controls held for `peer`'s vehicle until changed: {"throttle", "steer",
## "strafe", "lift" (each -1..1), "aim_yaw", "aim_pitch" (radians), "fire",
## "fire2", "missile", "smoke", "brake", "hover" (true / false)}. What's left
## out is let go.
func hold(peer: int, d: Dictionary) -> void:
	var v: Vehicle = seats.get(peer)
	var s := in_hand(peer)
	if v == null and s == null:
		return
	# (left out, the sight stays where it is: along the gun, or where he was looking)
	var sight := v.rotation.y + v.turret_yaw if v != null else CommanderBody.hands(s).aim_yaw
	var inp := PilotInput.new()
	inp.throttle = float(d.get("throttle", 0.0))
	inp.steer = float(d.get("steer", 0.0))
	inp.strafe = float(d.get("strafe", 0.0))
	inp.lift = float(d.get("lift", 0.0))
	inp.aim_yaw = float(d.get("aim_yaw", sight))
	inp.aim_pitch = float(d.get("aim_pitch", 0.0))
	for pair: Array in [["fire", PilotInput.FIRE], ["fire2", PilotInput.FIRE2], ["missile", PilotInput.MISSILE],
			["smoke", PilotInput.SMOKE], ["brake", PilotInput.BRAKE], ["hover", PilotInput.HOVER],
			["follow", PilotInput.FOLLOW], ["aim", PilotInput.AIM], ["jump", PilotInput.JUMP], ["melee", PilotInput.MELEE], ["sidearm", PilotInput.SIDEARM]]:
		if bool(d.get(String(pair[0]), false)):
			inp.buttons |= int(pair[1])
	inp.snap()
	_held[peer] = inp


## The host has flown `v`'s tick: tell its pilot where that left her, and how
## her weapons stand.
func flown(v: Vehicle) -> void:
	var peer := v.pilot_peer
	if peer == world.local_peer:
		_tele = _weapons(v)
	elif peer > 0 and peer in world.ready_peers:
		_rpc_flown.rpc_id(peer, v.eid, v.pilot_in.seq, PilotDrive.capture(v), _weapons(v))


## Ticks for a vehicle, as its pilot would send them (the test port, and the
## host's own player): flown one a tick, in order.
func feed(v: Vehicle, inp: PilotInput) -> void:
	if not v.piloted:
		return
	v.pilot_queue.append(inp)
	while v.pilot_queue.size() > QUEUE_MOST:
		v.pilot_queue.pop_front()


@rpc("any_peer", "call_remote", "unreliable_ordered", CHANNEL)
func _rpc_input(eid: int, data: PackedByteArray) -> void:
	if not world.srv:
		return
	if data.size() == 0 or data.size() % PilotInput.BYTES != 0 or data.size() > PilotInput.BYTES * RESEND:
		return
	var from := multiplayer.get_remote_sender_id()
	world.log_input(from, {"t": "@pilot", "eid": eid, "data": data})
	take_input(from, eid, data)


## (host) Ticks of a player's hands as his computer sent them: for the vehicle
## he flies, or else for his commander. Kept with the battle's orders, and
## given again from them (OrderFeed) as they were given here.
func take_input(from: int, eid: int, data: PackedByteArray) -> void:
	var v: Vehicle = seats.get(from)
	var b := StreamPeerBuffer.new()
	b.data_array = data
	if v == null:
		# no vehicle: his commander's hands, of which only the latest matter
		var s := in_hand(from)
		if s == null or s.eid != eid:
			return
		for i in data.size() / PilotInput.BYTES:
			var hands := PilotInput.read(b)
			if _last.has(from) and not PilotInput.newer(hands.seq, int(_last[from])):
				continue
			_last[from] = hands.seq
			CommanderBody.take_hands(s, hands)
		return
	if v.eid != eid:
		return
	for i in data.size() / PilotInput.BYTES:
		var inp := PilotInput.read(b)
		if _last.has(from) and not PilotInput.newer(inp.seq, int(_last[from])):
			continue  # (had it already: every tick is sent a few times over)
		_last[from] = inp.seq
		feed(v, inp)


func _weapons(v: Vehicle) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(TELE.size())
	var now := world.time
	t[0] = 1.0 - clampf(v.cannon_t / maxf(v.cannon_interval(), 0.01), 0.0, 1.0) if bool(v.vdef.get("cannon", false)) else -1.0
	t[1] = 1.0 if v.mg_t <= 0.0 else 0.0
	t[2] = v.atgm_left
	t[3] = 1.0 if now > v.atgm_t else 0.0
	t[4] = v.sam_left
	t[5] = 1.0 if now > v.sam_t else 0.0
	t[6] = 1.0 - clampf(v.rockets.ready_in / RocketPods.RELOAD, 0.0, 1.0) if int(v.vdef.get("rockets", 0)) > 0 else -1.0
	t[7] = v.smoke_left
	t[8] = (1.0 - clampf((v.arty_t - now) / maxf(float(v.vdef.art.get("cd", 18.0)), 0.01), 0.0, 1.0) if v.artillery.salvo <= 0 else 0.0) if v.vdef.has("art") else -1.0
	t[9] = v.health_frac()
	t[10] = v.pilot_lock.eid if is_instance_valid(v.pilot_lock) and not v.pilot_lock.gone else 0
	return t


# --- the pilot's own computer ------------------------------------------------------------

## How the weapons of the vehicle flown here stand, by name (`TELE`): reloads
## as 0..1 (1: ready; -1: she has no such weapon), counts as counts.
func telemetry() -> Dictionary:
	var d := {}
	for i in TELE.size():
		d[TELE[i]] = _tele[i] if i < _tele.size() else 0.0
	return d


## How the kit of the commander in hand here stands, by name (`BODY_TELE`).
func body_telemetry() -> Dictionary:
	var d := {}
	for i in BODY_TELE.size():
		d[BODY_TELE[i]] = _body_tele[i] if i < _body_tele.size() else -1.0
	return d


@rpc("authority", "call_remote", "unreliable_ordered", CHANNEL)
func _rpc_body(eid: int, kit: PackedFloat32Array) -> void:
	if not world.srv and is_instance_valid(body) and body.eid == eid:
		_body_tele = kit


## A soldier came into a player's hands or out of them (the host's word, as
## it arrives here).
func body_changed(s: Soldier) -> void:
	if not is_instance_valid(s):
		return
	# (cview: not in a replay, where the peer numbers are the recording's)
	var mine := s.ctl_peer == world.local_peer and cview != null and not s.gone
	if mine and body != s:
		body = s
		_body_tele = PackedFloat32Array()
		_clock = 0.0
		_clock_at = world.time
		if vehicle == null:
			controls = PilotInput.new()
			controls.aim_yaw = s.rotation.y
	elif not mine and body == s:
		body = null
	_sync_view()


## The commander's view is up while he's in hand and the player isn't in a
## vehicle's seat (whose view has the screen then).
func _sync_view() -> void:
	if cview == null:
		return
	var want: Soldier = body if vehicle == null and is_instance_valid(body) and not body.gone else null
	if cview.s == want:
		return
	if cview.s != null:
		cview.leave()
	if want != null:
		cview.enter(want)


## Out of his body here and now, without the host's word (the battle has ended).
func body_lost() -> void:
	body = null
	_sync_view()


## One tick of the player's hands on his commander: numbered and sent (or,
## on the host, his at once).
func _body_tick(dt: float) -> void:
	if body == null:
		return
	if not is_instance_valid(body) or body.gone or body.ctl_peer != world.local_peer:
		body_lost()
		return
	if not world.srv:
		# (one a tick of the battle's time, as a vehicle's are: not one a frame)
		_clock = minf(_clock + maxf(0.0, world.time - _clock_at), dt * 2.0)
		_clock_at = world.time
		if _clock < dt - 0.00001:
			return
		_clock -= dt
	_seq = (_seq + 1) & 0xFFFF
	var inp := cview.hands_now() if cview != null and cview.s == body else controls.copy()
	inp.seq = _seq
	inp.snap()
	if OS.has_environment("FL_DEBUG_PILOT") and _seq % 60 == 0:
		print("PILOT commander at=%s height=%.1f canopy=%s life=%d hands=(%.1f, %.1f)" % [body.position.snapped(Vector3.ONE * 0.1), body.position.y - world.ground_y(body.position), CommanderBody.in_air(body), body.life, inp.throttle, inp.strafe])
	if world.srv:
		_log_own(body.eid, inp)
		CommanderBody.take_hands(body, inp)
		return
	var b := StreamPeerBuffer.new()
	inp.write(b)
	_rpc_input.rpc_id(1, body.eid, b.data_array)


## (host) The host's own player's hands this tick, kept with the battle's
## orders: given again after the vehicles' own (World.late_hook), where they
## were given here.
func _log_own(eid: int, inp: PilotInput) -> void:
	if world.orders:
		var b := StreamPeerBuffer.new()
		inp.write(b)
		world.log_input(world.local_peer, {"t": "@pilot", "eid": eid, "data": b.data_array, "own": true})


## Ask for a vehicle's controls / hand back the one flown here.
func request(v: Vehicle) -> void:
	world.send_cmd({"t": "pilot", "vehicle": v.eid})


func release() -> void:
	world.send_cmd({"t": "unpilot"})


## A vehicle's pilot changed (the host's word, as it arrives here).
func seat_changed(v: Vehicle) -> void:
	var mine := v.piloted and v.pilot_peer == world.local_peer and world.has_view and not v.gone
	if mine and vehicle != v:
		if vehicle != null:
			_alight()
		vehicle = v
		_sync_view()  # (his commander's view, if it was he who climbed in, makes way)
		v.pilot_local = not world.srv
		v._pred_off = Vector3.ZERO
		v._ip_a = v.transform
		v._ip_b = v.transform
		_history.clear()
		_tele = PackedFloat32Array()
		_clock = 0.0
		_clock_at = world.time
		corrections = 0
		worst_correction = 0.0
		controls = PilotInput.new()
		controls.aim_yaw = v.rotation.y + v.turret_yaw
		controls.buttons = PilotInput.HOVER
		if view:
			view.enter(v)
	elif not mine and vehicle == v:
		_alight()


## Out of the seat here and now, without the host's word (the battle has
## ended and takes no more orders).
func vehicle_lost() -> void:
	if vehicle != null:
		_alight()


func _alight() -> void:
	var v := vehicle
	vehicle = null
	_history.clear()
	if is_instance_valid(v):
		v.pilot_local = false
		v._pred_off = Vector3.ZERO
		v.net_pos = v.position
		v.net_yaw = v.rotation.y
	if view:
		view.leave()
	if body != null and is_instance_valid(v):
		# out beside her: looking the way she faces
		controls = PilotInput.new()
		controls.aim_yaw = v.rotation.y
	_sync_view()


## One tick of the player's own hands: numbered, flown here at once (unless
## this is the host, which flies it in its turn anyway), and sent.
func local_tick(dt: float) -> void:
	if vehicle == null:
		_body_tick(dt)
		return
	if not is_instance_valid(vehicle) or vehicle.gone:
		_alight()
		return
	if world.srv:
		_seq = (_seq + 1) & 0xFFFF
		var mine := controls.copy()
		mine.seq = _seq
		mine.snap()
		if view != null:
			view.lay(mine)
		_log_own(vehicle.eid, mine)
		feed(vehicle, mine)
		return
	# His ticks keep the battle's time, not this computer's: a host running
	# slow (or paused, or fast-forwarded) flies as many ticks a second as it
	# simulates, and one made here for each of those is one it will fly.
	_clock = minf(_clock + maxf(0.0, world.time - _clock_at), dt * 6.0)
	_clock_at = world.time
	while _clock >= dt - 0.00001:
		_clock -= dt
		_local_step(dt)


func _local_step(dt: float) -> void:
	_seq = (_seq + 1) & 0xFFFF
	var inp := controls.copy()
	inp.seq = _seq
	inp.snap()
	if view != null:
		view.lay(inp)
	_dt = dt
	_history.append(inp)
	while _history.size() > HISTORY_MOST:
		_history.pop_front()
	PilotDrive.step(vehicle, inp, dt)
	vehicle.ip_capture()
	var b := StreamPeerBuffer.new()
	for i in range(maxi(0, _history.size() - RESEND), _history.size()):
		_history[i].write(b)
	_rpc_input.rpc_id(1, vehicle.eid, b.data_array)
	if OS.has_environment("FL_DEBUG_PILOT") and _seq % 60 == 0:
		print("PILOT %s at=%s speed=%.1f waiting=%d corrections=%d worst=%.3f" % [vehicle.vkind, vehicle.position.snapped(Vector3.ONE * 0.1), vehicle.speed, _history.size(), corrections, worst_correction])


@rpc("authority", "call_remote", "unreliable_ordered", CHANNEL)
func _rpc_flown(eid: int, seq: int, state: PackedFloat32Array, weapons: PackedFloat32Array) -> void:
	if world.srv or vehicle == null or vehicle.eid != eid:
		return
	_tele = weapons
	reconcile(vehicle, seq, state)


## The host had `v` at `state` after flying tick `seq`: put her there, and fly
## again the ticks made here since.
func reconcile(v: Vehicle, seq: int, state: PackedFloat32Array) -> void:
	while not _history.is_empty() and not PilotInput.newer(_history[0].seq, seq):
		_history.pop_front()
	var was := v.position
	PilotDrive.restore(v, state)
	for inp in _history:
		PilotDrive.step(v, inp, _dt)
	var moved := v.position - was
	var far := moved.length()
	if far < 0.0005:
		return
	corrections += 1
	worst_correction = maxf(worst_correction, far)
	# she's drawn where she was a moment longer, and brought across smoothly
	v._ip_a.origin += moved
	v._ip_b.origin += moved
	v._pred_off = (v._pred_off - moved).limit_length(3.0) if far < 6.0 else Vector3.ZERO
