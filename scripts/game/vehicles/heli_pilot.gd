class_name HeliPilot
extends RefCounted
## (host) A helicopter's pilot at the controls: every rotorcraft phase (a troop
## lift's sorties, a supply run, a gunship's orbit, the fast-rope hover, a sling
## load) is flown through fly_to, which hands the stick to the flight model
## (HelicopterFlight); hover_over, lift_off and landing_spot are the moves they
## share, and spool winds the rotor up and back to ground idle.

const ROTOR_IDLE := 0.35

var rotor_idle := 20.0  # s she's sat on the ground with nothing to do
var rotor_want := false  # the crew want the rotor at flight speed
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## Every rotorcraft phase flies the same way (see HelicopterFlight): given
## only where to be, the pilot works out the height to cross the ground at
## and the speed, climbing out after lift-off and down a glide path to goal.
func fly_to(goal: Vector3, dt: float, face := INF) -> bool:
	var v := _v
	v.flight.step(v, goal, dt, face)
	v.position.y = maxf(v.position.y, ground(v.position))
	v.flight_pitch = v.flight.pitch
	v.flight_roll = v.flight.roll
	return v.flight.settled(v, goal)


## A low hover over the spot, where she stops before setting down (with a
## load, a few metres clear of the ground before lowering it).
func hover_over(p: Vector3) -> Vector3:
	var v := _v
	return Vector3(p.x, ground(p) + (v.sling_hang() + 3.0 if v.sling_cargo != null else HelicopterFlight.HOVER_AGL), p.z)


## The rotor winds up to flight speed before she lifts, and stays there on
## the ground while she's busy (troops piling out, a quick turnaround); left
## sitting with nothing to do, the crew throttle back to ground idle.
func spool(dt: float, wanted: bool) -> bool:
	var v := _v
	if v.position.y - v.world.ground_y(v.position) > 0.3:
		v.rotor_rpm = 1.0
		rotor_idle = 0.0
		rotor_want = true
		return true
	rotor_idle = 0.0 if wanted else rotor_idle + dt
	rotor_want = wanted or rotor_idle < 20.0
	var target_v := 1.0 if rotor_want else ROTOR_IDLE
	v.rotor_rpm = move_toward(v.rotor_rpm, target_v, dt * (0.3 if target_v > v.rotor_rpm else 0.08))
	return v.rotor_rpm >= 0.999


## Lift into the hover check, a couple of metres up (and the load clear of
## the ground): rotor at flight speed first, then up, steady, ready to go.
## True once she's there (at once if she's already flying).
func lift_off(dt: float) -> bool:
	var v := _v
	var agl := v.position.y - v.world.ground_y(v.position)
	var hover := HelicopterFlight.HOVER_AGL + v.sling_hang()
	if not spool(dt, true):
		fly_to(Vector3(v.position.x, ground(v.position), v.position.z), dt)
		return false
	if agl > hover + 1.0:
		return true
	fly_to(Vector3(v.position.x, ground(v.position) + hover, v.position.z), dt)
	return agl >= hover - 0.35 and absf(v.velocity.y) < 0.6


## Where she sits over p: the ground, or the sea's surface over deep water, and her skids.
func ground(p: Vector3) -> float:
	var v := _v
	return maxf(0.0, v.world.ground_y(p)) + 0.15


## Somewhere to put down near p: open ground, nothing built on it.
func landing_spot(p: Vector3) -> Vector3:
	var v := _v
	for ring: float in [0.0, 6.0, 11.0, 16.0]:
		var n := 1 if ring == 0.0 else 8
		for i in n:
			var q: Vector3 = Vector3(p.x, 0.0, p.z) + Vector3(cos(i * TAU / n), 0, sin(i * TAU / n)) * ring
			if not Defs.in_map(q, 8.0) or v.world.nav.vkind_at(q, v.is_tracked()) != Nav.FREE or not v.world.terrain.landform.fits(q, Vector2(5, 5), 0.0):
				continue
			var clear := true
			for st: Variant in v.world.structures_near(q, 6.0):
				if not st.gone and st.skind != StructureKind.FLOOR and Defs.flat(st.position - q).length() < st.radius + 4.0:
					clear = false
					break
			if clear:
				return q
	return Vector3(p.x, 0.0, p.z)
