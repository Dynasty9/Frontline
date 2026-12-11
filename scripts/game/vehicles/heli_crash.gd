class_name HeliCrash
extends RefCounted
## (host) A helicopter that's shot down falls; she doesn't vanish. With the
## tail rotor or the controls shot away she winds up into a spin against the
## main rotor's torque, rolling and pitching about, and comes down hard, still
## carrying her speed. With only the engines gone the pilot drops the
## collective and autorotates: nose down to keep the rotor turning, a steep
## glide, a flare at the bottom and a heavy landing that some of the men
## inside walk away from. Either way she breaks up and burns where her fall
## takes her, on whatever is under her; over deep water she ditches and sinks.
##
## How she's coming down is Vehicle.crashing (0 while she flies).

const SPIN := 1
const AUTOROTATE := 2

var tilt := Vector2.ZERO  # (pitch, roll) the wreck comes to rest at
var _v: Vehicle
var _t := 0.0


func _init(v: Vehicle) -> void:
	_v = v


## Shot down in the air: how she comes down (see the class notes).
func begin() -> void:
	var v := _v
	var agl := v.position.y - maxf(0.0, v.world.ground_y(v.position))
	# too low to settle into autorotation: she just falls
	v.crashing = SPIN if v.world.rng.randf() < 0.55 or agl < 8.0 else AUTOROTATE
	if v.crash_mode_next != 0:
		v.crashing = v.crash_mode_next
	_t = 0.0
	v.yaw_rate = v.flight.yaw_rate
	v.target = null
	v.forced_target = null
	v.world.stat("heli_going_down")


## Down she comes, spinning or autorotating, until she hits the ground (or
## the water).
func tick(dt: float) -> void:
	var v := _v
	if dt <= 0.0:
		return
	_t += dt
	var t := _t
	var agl := v.position.y - maxf(0.0, v.world.ground_y(v.position))
	var flat := Defs.flat(v.velocity)
	var ph := float(v.eid % 13)
	if v.crashing == SPIN:
		# the airframe winds up against the rotor's torque (the rotor turns
		# anticlockwise seen from above, so she spins the other way)
		v.yaw_rate = move_toward(v.yaw_rate, -4.2, 2.4 * dt)
		# the rotor still holds her up a little, less and less
		var holding := clampf(0.8 - t * 0.3, 0.2, 0.8)
		v.velocity.y -= 9.81 * (1.0 - holding) * dt
		# the tilted disc drags her round in a widening corkscrew
		flat = flat * exp(-0.35 * dt) + Defs.dir_of(v.rotation.y + 1.3) * (2.5 * minf(1.0, t) * dt)
		var shake := minf(1.0, t / 1.2)
		v.flight_pitch = (-0.18 + sin(t * 2.6 + ph) * 0.22) * shake
		v.flight_roll = sin(t * 1.9 + ph * 0.7) * 0.45 * shake
	else:
		# autorotation: nose down for airspeed, a steady steep glide, and a
		# flare near the ground that trades the speed for a softer landing
		v.yaw_rate = move_toward(v.yaw_rate, 0.25, 0.5 * dt)
		var fwd := Defs.dir_of(v.rotation.y)
		var along := flat.dot(fwd)
		var drift := flat - fwd * along
		if agl > 7.0:
			along = move_toward(along, 13.0, 3.0 * dt)
			v.velocity.y = move_toward(v.velocity.y, -8.5, 5.0 * dt)
			v.flight_pitch = lerpf(v.flight_pitch, -0.2, 1.0 - exp(-dt * 2.0))
		else:
			along = move_toward(along, 2.0, 7.0 * dt)
			v.velocity.y = move_toward(v.velocity.y, -3.2, 9.0 * dt)
			v.flight_pitch = lerpf(v.flight_pitch, 0.32, 1.0 - exp(-dt * 4.0))
		flat = fwd * along + drift * exp(-1.5 * dt)
		v.flight_roll = lerpf(v.flight_roll, sin(t * 1.3 + ph) * 0.1, 1.0 - exp(-dt * 3.0))
	v.rotation.y = wrapf(v.rotation.y + v.yaw_rate * dt, -PI, PI)
	v.velocity = Vector3(flat.x, v.velocity.y, flat.z)
	var np := v.position + v.velocity * dt
	if Defs.in_map(np, 6.0):
		v.position = np
	else:
		v.position.y = np.y
		v.velocity.x = 0.0
		v.velocity.z = 0.0
	v.speed = Defs.flat(v.velocity).length()
	v.flags = Vehicle.F_CRASH | Vehicle.F_SPOOL
	var ground := maxf(0.0, v.world.ground_y(v.position))
	if v.position.y <= ground + 0.3 or _t > 15.0:
		v.position.y = ground + 0.3
		var hard := clampf((-v.velocity.y + v.speed * 0.25) / 12.0, 0.15, 1.5)
		if v.crashing == SPIN:
			# rolled right over onto her side, nose dug in
			tilt = Vector2(v.world.rng.randf_range(-0.25, 0.0), (1.0 if v.world.rng.randf() < 0.5 else -1.0) * v.world.rng.randf_range(1.2, 1.5))
		else:
			# slumped where the undercarriage gave way, nose down
			tilt = Vector2(v.world.rng.randf_range(-0.16, -0.04), (1.0 if v.world.rng.randf() < 0.5 else -1.0) * v.world.rng.randf_range(0.08, 0.22))
		v.world.stat("heli_crashed")
		if v.world.water != null and v.world.terrain != null and v.world.water.deep_at(v.position) and not v.world.water.on_deck(v.position):
			_ditch(hard)
			return
		v.knockout.wreck_out(hard)


## Down in deep water: she breaks up and sinks, and whoever gets out swims
## for the nearest bank (if it's near enough to make).
func _ditch(hard: float) -> void:
	var v := _v
	var shore := v.world.nav.nearest_walkable(v.position)
	var near := Defs.flat(shore - v.position).length() < 60.0
	for s: Variant in v._aboard():
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			s.riding = null
			s.unhide(v.world.nav.nearest_walkable(shore + Vector3(v.world.rng.randf_range(-3, 3), 0, v.world.rng.randf_range(-3, 3))))
			s.take_damage(v.world.rng.randf_range(30.0, 110.0) * (0.5 + hard) if near else 999.0, null, Vector3.UP, "explosion")
	v.passengers.clear()
	v.rider = null
	var sea := Vector3(v.position.x, 0.0, v.position.z)
	v.world.fx_event([Fx.EXPLODE, sea + Vector3(0, 1.2, 0), 1.4, "fuel"])  # (above the water: fire, not spray)
	v.world.fx_event([Fx.DEBRIS, sea + Vector3(0, 0.8, 0), Color(0.3, 0.3, 0.3), 14])
	v.world.fx_event([Fx.SINK, v.eid, sea])
	v.world.stat("heli_ditched")
	v.world.despawn(v)
