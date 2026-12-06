class_name Pilot
extends Node
## Players at vehicles' controls.
##
## A player takes one of his side's vehicles and drives, flies or steers it
## himself (the "pilot" order; "unpilot" hands it back to its crew). The host
## still moves it, as it moves everything: his computer sends what his hands
## are doing, thirty times a second, each tick numbered, and the host flies
## those ticks in turn (`Vehicle._pilot_tick`).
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


func _ready() -> void:
	if world.has_view and not world.settings.get("replay", false):
		view = PilotView.new()
		view.name = "View"
		view.pilot = self
		view.world = world
		add_child(view)


# --- the host ----------------------------------------------------------------------------

## `peer` takes `v`'s controls. False if he can't have them: someone else
## has, or it's a wreck in the making, or hanging under a helicopter.
func take(peer: int, v: Vehicle) -> bool:
	if not world.srv or v.gone or v.piloted or v.slung_by != null or v.crashing != 0:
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
	v._pilot_starve = 0.0
	v._pilot_bank = 0.0
	# whatever the crew were about is dropped: the route, the target, the plan
	v.path = PackedVector3Array()
	v.path_i = 0
	v.target = null
	v.forced_target = null
	v.fire_queue.clear()
	v.brain_state = ""
	world.push_props(v, {"pilot": peer})
	world.stat("pilot_take")
	seat_changed(v)
	return true


## `peer` lets go of whatever he has, and its crew take over where it is.
func leave(peer: int) -> void:
	var v: Vehicle = seats.get(peer)
	seats.erase(peer)
	_last.erase(peer)
	_held.erase(peer)
	if v == null or not is_instance_valid(v):
		return
	v.piloted = false
	v.pilot_peer = 0
	v.pilot_queue.clear()
	v.pilot_lock = null
	if not v.gone:
		world.push_props(v, {"pilot": 0})
		world.stat("pilot_leave")
	seat_changed(v)


## Each tick: a seat whose vehicle is lost is given up.
func host_tick() -> void:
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
	if not seats.has(peer):
		return
	var v: Vehicle = seats[peer]
	var inp := PilotInput.new()
	inp.throttle = float(d.get("throttle", 0.0))
	inp.steer = float(d.get("steer", 0.0))
	inp.strafe = float(d.get("strafe", 0.0))
	inp.lift = float(d.get("lift", 0.0))
	inp.aim_yaw = float(d.get("aim_yaw", v.rotation.y + v.turret_yaw))
	inp.aim_pitch = float(d.get("aim_pitch", 0.0))
	for pair: Array in [["fire", PilotInput.FIRE], ["fire2", PilotInput.FIRE2], ["missile", PilotInput.MISSILE],
			["smoke", PilotInput.SMOKE], ["brake", PilotInput.BRAKE], ["hover", PilotInput.HOVER]]:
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
	var from := multiplayer.get_remote_sender_id()
	var v: Vehicle = seats.get(from)
	if v == null or v.eid != eid or data.size() % PilotInput.BYTES != 0 or data.size() > PilotInput.BYTES * RESEND:
		return
	var b := StreamPeerBuffer.new()
	b.data_array = data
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
	t[6] = 1.0 - clampf(v.rocket_t / 9.0, 0.0, 1.0) if int(v.vdef.get("rockets", 0)) > 0 else -1.0
	t[7] = v.smoke_left
	t[8] = (1.0 - clampf((v.arty_t - now) / maxf(float(v.vdef.art.get("cd", 18.0)), 0.01), 0.0, 1.0) if v._salvo <= 0 else 0.0) if v.vdef.has("art") else -1.0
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


## One tick of the player's own hands: numbered, flown here at once (unless
## this is the host, which flies it in its turn anyway), and sent.
func local_tick(dt: float) -> void:
	if vehicle == null:
		return
	if not is_instance_valid(vehicle) or vehicle.gone:
		_alight()
		return
	if world.srv:
		_seq = (_seq + 1) & 0xFFFF
		var mine := controls.copy()
		mine.seq = _seq
		mine.snap()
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
