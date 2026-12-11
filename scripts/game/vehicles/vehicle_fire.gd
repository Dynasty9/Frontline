class_name VehicleFire
extends RefCounted
## (server) A hit that leaves a vehicle badly hurt may set it burning (fuel or
## hydraulic fluid from a holed line, oil in the engine bay, the stowage on
## the hull), the more likely the harder the hit and the thinner the armour: a
## soft-skin truck or a technical goes up readily, a tank seldom. Once alight
## it burns on: the fire eats it until it's put out or it brews up. Whoever
## rides in the back gets out at once. The crew fights it with the hand
## extinguishers, which sometimes works; a modern tank's or IFV's automatic
## system floods the engine bay the moment it starts and most often has it out
## in a second or two, but it has one charge. Engineers (or a repair truck)
## put it out first thing.
##
## Whether it's burning is Vehicle.on_fire (clients see F_BURNING).

## [chance a hit that leaves it under CATCH_BELOW catches it, by armour (0 soft
## skin, 1 light, 2 heavy)]
const CATCH := [0.45, 0.25, 0.12]
const CATCH_BELOW := 0.25  # (of its strength left)
const EATS := 0.009  # (of its whole strength a second, at the height of it: a quarter in half a minute)
## [chance a second, at full heat, that a fire it stands in sets it alight;
## its paint and tyres burning, of its whole strength a second] by armour.
## A truck or a technical in burning grass, or parked against a burning
## house, soon catches: tyres, fuel lines, a canvas tilt, the load. Light
## armour's rubber and stowage seldom do, and a tank drives through a grass
## fire as through smoke.
const SCORCH := [[0.14, 0.006], [0.025, 0.0], [0.0, 0.0]]

var _v: Vehicle
var _t := 0.0  # how long it's been burning
var _halon := true  # a modern hull's automatic extinguisher still charged


func _init(v: Vehicle) -> void:
	_v = v


## (server) It's just been hit for `amount`: does that set it alight?
func maybe_catch(amount: float) -> void:
	var v := _v
	if v.is_air() or v.is_boat() or v.is_auto() or v.base() in ["uav", "ugv"] or v.hp > v.max_hp * CATCH_BELOW:
		return
	var armour := clampi(int(v.vdef.get("armor", 0)), 0, 2)
	var p := float(CATCH[armour]) * clampf(0.5 + 3.0 * amount / maxf(v.max_hp, 1.0), 0.5, 1.6)
	if v.world.rng.randf() < p:
		catch()


## (server) It's alight: the alarm goes up and whoever's in the back bails out.
func catch() -> void:
	var v := _v
	if v.on_fire or v.gone or v.hp <= 0.0:
		return
	v.on_fire = true
	_t = 0.0
	v.world.stat("vehicle_fire")
	v.world.send_msg(v.team, "alert", "%s is on fire at %s!" % [v.display_name(), Defs.grid_ref(v.position)], v.position)
	if not v.passengers.is_empty():
		v.keep_aboard = false
		v.dismount()


## (server, once a second) It stands in a fire's heat, `heat` 0..1 (a grass
## fire round it, a burning building beside it).
func scorch(heat: float) -> void:
	var v := _v
	if v.gone or v.hp <= 0.0 or v.on_fire or v.is_air() or v.is_boat():
		return
	var row: Array = SCORCH[clampi(int(v.vdef.get("armor", 0)), 0, 2)]
	if float(row[1]) > 0.0:
		v.hp -= v.max_hp * float(row[1]) * heat
		if v.hp <= 0.0:
			v.world.stat("vehicle_burnt_out")
			v.knockout.destroyed()
			return
	if v.world.rng.randf() < float(row[0]) * heat:
		v.world.stat("vehicle_fire_caught")
		catch()


## A fire-suppression system: modern armour on the Coalition side and the
## Rebels' newest (a tier-2 or better tracked or armoured hull).
func has_halon() -> bool:
	var v := _v
	return int(v.vdef.get("armor", 0)) >= 1 and int(v.vdef.get("tier", 1)) >= 2


## (server) Burning: the automatic system has one go at it, the crew keep
## at it with the hand extinguishers, and meanwhile it eats the hull away.
func tick(dt: float) -> void:
	var v := _v
	_t += dt
	if _halon and has_halon() and _t > 1.2:
		_halon = false
		if v.world.rng.randf() < 0.75:
			out("extinguisher")
			return
	# the crew at it with the hand extinguishers: a chance a second, best early
	# while it's small
	if v.world.rng.randf() < dt * (0.05 if _t < 10.0 else 0.015):
		out("crew")
		return
	# it grows over its first seconds, then eats the hull away
	v.hp -= v.max_hp * EATS * clampf(_t / 6.0, 0.3, 1.0) * dt
	if v.hp <= 0.0:
		v.world.stat("vehicle_burnt_out")
		v.knockout.destroyed()


func out(how: String) -> void:
	var v := _v
	v.on_fire = false
	v.world.stat("vehicle_fire_out_" + how.replace(" ", "_"))
	if not v.is_auto():
		v.world.send_msg(v.team, "info", "%s: fire's out." % v.display_name(), v.position)
