class_name PilotDrive
extends RefCounted
## A vehicle moved by a player at its controls, one tick at a time: the same
## engine, tyres, tracks, hull or rotor the AI crews work, answering the
## pedals, wheel and stick instead of a route.
##
## The host runs this for every piloted vehicle. The pilot's own computer runs
## it too, a little ahead of the host's word, so the vehicle answers his hands
## at once (`Pilot`): everything it reads is on both - the ground and what it's
## made of, the vehicle's own handling - except the map of what's in the way,
## which only the host keeps. What a vehicle runs into is the host's to say.

## How many numbers `capture` takes.
const STATE := 21


static func step(v: Vehicle, inp: PilotInput, dt: float) -> void:
	match v.base():
		"attack_heli", "lift_heli":
			_fly(v, inp, dt)
		"uav":
			_uav(v, inp, dt)
		"boat":
			# (the helm is put over to port to turn her to port: a positive
			# rudder swings her bow left, a positive wheel steers right)
			v.boat_hull.tick(dt, inp.throttle, -inp.steer)
		_:
			_ground(v, inp, dt)
	_lay(v, inp, dt)


## Wheels and tracks: the pedal asks for a speed, the engine and the brakes
## get there as fast as they can, and the wheel turns her no tighter than
## full lock, or than the tyres will hold at the speed she's doing.
static func _ground(v: Vehicle, inp: PilotInput, dt: float) -> void:
	var h: Array = v._handling()
	var p: Dictionary = v.motion_profile()
	var tracked := v.is_tracked()
	var vmax := float(v.vdef.speed) * v.world.terrain.speed_mul(v.position, true, tracked)
	var want := inp.throttle * vmax * (1.0 if inp.throttle >= 0.0 else float(h[3]))
	var rate := float(h[1])
	if inp.has(PilotInput.BRAKE):
		want = 0.0
		rate = float(h[1]) * 1.4
	elif inp.throttle == 0.0:
		rate = float(h[1]) * 0.3  # foot off: she rolls on against the engine
	elif absf(want) > absf(v.speed) and want * v.speed >= 0.0:
		rate = float(h[0])
	v.speed = move_toward(v.speed, want, rate * dt)
	var turn := 0.0
	if tracked:
		# skid steer: she'll turn on the spot, and wider the faster she goes
		var ymax := float(p.hull_turn) * (1.0 - 0.45 * clampf(absf(v.speed) / maxf(vmax, 0.1), 0.0, 1.0))
		turn = -inp.steer * ymax
		v.yaw_rate = move_toward(v.yaw_rate, turn, float(p.hull_accel) * dt)
	else:
		var kmax := tan(v._max_steer()) / v._wheelbase()
		var k := minf(kmax, float(h[2]) / maxf(v.speed * v.speed, 0.01))
		turn = -inp.steer * k * v.speed  # (backing, the same lock swings her the other way)
		v.yaw_rate = move_toward(v.yaw_rate, turn, float(p.hull_accel) * dt)
		v.yaw_rate = clampf(v.yaw_rate, -kmax * absf(v.speed), kmax * absf(v.speed))
	v.rotation.y = wrapf(v.rotation.y + v.yaw_rate * dt, -PI, PI)
	v.hull.move_by(Defs.dir_of(v.rotation.y) * v.speed, dt)


static func _fly(v: Vehicle, inp: PilotInput, dt: float) -> void:
	v.heli_pilot.spool(dt, true)
	v.flight.step_manual(v, inp, dt)
	v.position.y = maxf(v.position.y, v.heli_pilot.ground(v.position))
	v.flight_pitch = v.flight.pitch
	v.flight_roll = v.flight.roll


## A small drone: it goes the way the stick is pushed, level, and holds the
## height it's left at.
static func _uav(v: Vehicle, inp: PilotInput, dt: float) -> void:
	var p: Dictionary = v.motion_profile()
	var spd := float(v.vdef.speed)
	var turn := -inp.steer * float(p.hull_turn)
	if inp.has(PilotInput.FOLLOW):
		turn = follow_rate(v, inp, float(p.hull_turn))
	v.yaw_rate = move_toward(v.yaw_rate, turn, float(p.hull_accel) * dt)
	v.rotation.y = wrapf(v.rotation.y + v.yaw_rate * dt, -PI, PI)
	var fwd := Defs.dir_of(v.rotation.y)
	var want := (fwd * inp.throttle + fwd.cross(Vector3.UP) * inp.strafe * 0.6) * spd
	v.velocity = Defs.flat(v.velocity).move_toward(want, 6.0 * dt)
	var np := v.position + v.velocity * dt
	if not Defs.in_map(np, 6.0):
		np = v.position
		v.velocity = Vector3.ZERO
	var ground := v.world.ground_y(np)
	np.y = clampf(v.position.y + inp.lift * 4.0 * dt, ground + 4.0, ground + 80.0)
	v.position = np


## With `PilotInput.FOLLOW` (an aircraft flown by where her pilot looks) the
## nose is swung toward the sight's bearing: hard while it's well off, easing
## in as it comes round, so it settles on it rather than swinging past. Any
## pedal he's putting in as well goes on top. The turn asked for (rad/s, left
## positive), no faster than `most`.
const FOLLOW_GAIN := 2.4

static func follow_rate(v: Vehicle, inp: PilotInput, most: float) -> float:
	var off := wrapf(inp.aim_yaw - v.rotation.y, -PI, PI)
	return clampf(off * FOLLOW_GAIN - inp.steer * most, -most, most)


## The gun follows the sight as fast as the turret traverses, and no faster.
static func _lay(v: Vehicle, inp: PilotInput, dt: float) -> void:
	var want := wrapf(inp.aim_yaw - v.rotation.y, -PI, PI)
	if v.base() == "attack_heli":
		want = clampf(want, -deg_to_rad(110.0), deg_to_rad(110.0))
	v._slew_turret(want, dt)
	v.pilot_pitch = inp.aim_pitch


## Everything `step` moves, as the host sends it to the pilot.
static func capture(v: Vehicle) -> PackedFloat32Array:
	var s := PackedFloat32Array()
	s.resize(STATE)
	s[0] = v.position.x
	s[1] = v.position.y
	s[2] = v.position.z
	s[3] = v.rotation.y
	s[4] = v.speed
	s[5] = v.yaw_rate
	s[6] = v.velocity.x
	s[7] = v.velocity.y
	s[8] = v.velocity.z
	s[9] = v.turret_yaw
	s[10] = v._traverse
	s[11] = v.boat_hull.throttle
	s[12] = v.boat_hull.rudder
	s[13] = v.boat_hull.sway
	s[14] = v.rotor_rpm
	if v.flight:
		s[15] = v.flight.pitch
		s[16] = v.flight.roll
		s[17] = v.flight.pitch_rate
		s[18] = v.flight.roll_rate
		s[19] = v.flight.yaw_rate
		s[20] = v.flight.lift
	return s


static func restore(v: Vehicle, s: PackedFloat32Array) -> void:
	if s.size() < STATE:
		return
	v.position = Vector3(s[0], s[1], s[2])
	v.rotation.y = s[3]
	v.speed = s[4]
	v.yaw_rate = s[5]
	v.velocity = Vector3(s[6], s[7], s[8])
	v.turret_yaw = s[9]
	v._traverse = s[10]
	v.boat_hull.throttle = s[11]
	v.boat_hull.rudder = s[12]
	v.boat_hull.sway = s[13]
	v.rotor_rpm = s[14]
	if v.flight:
		v.flight.pitch = s[15]
		v.flight.roll = s[16]
		v.flight.pitch_rate = s[17]
		v.flight.roll_rate = s[18]
		v.flight.yaw_rate = s[19]
		v.flight.lift = s[20]
		v.flight_pitch = s[15]
		v.flight_roll = s[16]
