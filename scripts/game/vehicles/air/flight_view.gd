class_name FlightView
extends RefCounted

# (view) A helicopter's model as the player sees her fly: the attitude the
# host flies her at, the hang and wander of a hover, and the downwash
# thrown out in a ring under her.

var _sway_t := 0.0  # a hovering helicopter's gentle wander
var _model_rest := Vector3.INF
var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## (view) A helicopter's attitude, as the host flies it, and what a pilot
## holding a hover looks like from outside: a slight nose-up hang and one side
## low against the tail rotor's push, never quite still. Low over the ground
## the downwash throws dust (or spray) out in a ring.
func tick(dt: float) -> void:
	var v := _v
	var bed := v.world.ground_y(v.position)
	var ground := maxf(0.0, bed)  # (the sea's surface over deep water)
	var agl := v.position.y - ground
	var air := clampf((agl - 0.3) / 1.5, 0.0, 1.0)
	var spd := Defs.flat(v.position - v._last_pos).length() / dt
	var hover := air * (1.0 - clampf(spd / 8.0, 0.0, 1.0))
	_sway_t += dt
	var ph := float(v.eid % 97) * 0.731
	var t := _sway_t
	if _model_rest == Vector3.INF:
		_model_rest = v.model.position
	v.model.position = _model_rest + Vector3(sin(t * 0.71 + ph) * 0.06, sin(t * 1.13 + ph * 1.7) * 0.05 + sin(t * 0.37 + ph) * 0.05, sin(t * 0.53 + ph * 2.3) * 0.06) * hover
	var wobble := air * (0.4 + 0.6 * hover)
	var pitch := v.flight_pitch + hover * 0.03 + sin(t * 0.9 + ph * 1.3) * 0.006 * wobble
	var roll := v.flight_roll + hover * 0.025 + sin(t * 1.27 + ph * 0.6) * 0.008 * wobble
	v.model.rotation.x = lerp_angle(v.model.rotation.x, pitch, 1.0 - exp(-dt * 10.0))
	v.model.rotation.z = lerp_angle(v.model.rotation.z, roll, 1.0 - exp(-dt * 10.0))
	if v._wash:
		var reach := v._hull_size().z * 0.5 * (2.2 if not Mats.coral else 3.6)  # (the city's loose sand lifts from much higher)
		var rpm := clampf((v._rotor_spd - 9.0) / 21.0, 0.0, 1.0)
		var vmax := maxf(1.0, float(v.vdef.speed))
		var strength := clampf(1.15 - agl / reach, 0.0, 1.0) * rpm * (1.0 - 0.6 * clampf(spd / vmax, 0.0, 1.0))
		if not v.visible:
			strength = 0.0
		var wet := bed < -0.1 or (v.world.water != null and v.world.terrain != null and v.world.water.wet_at(v.position) and not v.world.water.on_deck(v.position))
		v._wash.global_position = Vector3(v.position.x, ground + 0.1, v.position.z)
		VehicleFx.set_rotor_wash(v._wash, strength, wet)
