class_name PilotControls
extends RefCounted
## (host) A vehicle with a player at the controls: his ticks flown as they
## arrive (PilotDrive moves her, the same way his own computer does), and his
## triggers on the weapons. The guns keep their own rates of fire and reloads;
## what a player adds is the choice of when, and at what. Pilot sends his
## ticks into Vehicle.pilot_queue.

const CATCH_UP := 3  # of his ticks flown at most in one of the host's
const BANK := 20.0  # of his ticks it may fly ahead, earned one a tick
const ASSIST := 0.6  # how forgiving the sight is of a man just off its line (Combat.man_on_line)
const SPREAD := 0.004  # (and the same, growing with the range)
const MG_ACC := 1.8  # a hand-laid machine gun's odds on the man in its sight, against a crew's

var _v: Vehicle
var _starve := 0.0  # how long since a tick of his arrived
var _bank := 0.0  # ticks of his it may still fly: one earned a tick, a few kept in hand


func _init(v: Vehicle) -> void:
	_v = v


## He's just taken the controls (or given them up): nothing owed, nothing banked.
func reset() -> void:
	_starve = 0.0
	_bank = 0.0


## One tick with a player at the controls (the host): fly the ticks of his
## that have arrived, then whatever his triggers ask of the weapons.
##
## Each of his ticks is flown once, exactly as his own computer flew it, so
## the two agree on where she is. They don't arrive one a tick: the line and
## his frame rate bunch them. None waiting, she holds where she is for the
## moment; several, and the host flies up to three to catch up - but never,
## over time, more than one a tick (`_bank`), so nobody drives faster by
## sending more. Nothing heard for half a second and the hands come off:
## she's flown on with the controls let go.
func tick(dt: float) -> void:
	var v := _v
	v.rockets.ready_in -= dt
	v.target = null
	v.forced_target = null
	_bank = minf(_bank + 1.0, BANK)
	var flown := 0
	while not v.pilot_queue.is_empty() and _bank >= 1.0 and flown < CATCH_UP:
		v.pilot_in = v.pilot_queue.pop_front()
		_bank -= 1.0
		flown += 1
		_move(v.pilot_in, dt)
	if flown > 0:
		_starve = 0.0
	else:
		_starve += dt
		if _starve > 0.5:
			if v.pilot_in.buttons != PilotInput.HOVER or v.pilot_in.throttle != 0.0 or v.pilot_in.steer != 0.0 or v.pilot_in.strafe != 0.0 or v.pilot_in.lift != 0.0:
				v.pilot_in = v.pilot_in.copy()
				v.pilot_in.throttle = 0.0
				v.pilot_in.steer = 0.0
				v.pilot_in.strafe = 0.0
				v.pilot_in.lift = 0.0
				v.pilot_in.buttons = PilotInput.HOVER
			_move(v.pilot_in, dt)
	if not v.is_air() and not v.is_boat():
		if v.vdef.has("art"):
			v.artillery.tick(dt)
		if v.vdef.has("service"):
			v._service_tick(dt)
	_fire(v.pilot_in)
	v.rockets.tick()  # (a salvo she let go still ripples off the pods)
	v.world.pilot.flown(v)


## One of his ticks, flown: she moves as his hands have her, and meets what
## only the host knows is in the way.
func _move(inp: PilotInput, dt: float) -> void:
	var v := _v
	var hull_yaw := v.rotation.y
	var before := v.position
	PilotDrive.step(v, inp, dt)
	if v.is_air():
		v.sling.tick(dt)
	elif not v.is_boat():
		var crushes := v.is_tracked() and not v.is_light()
		if before != v.position or hull_yaw != v.rotation.y:
			v.hull.settle(before, hull_yaw, crushes)
		if not crushes:
			v.smash_t -= dt
			if v.smash_t <= 0.0:
				v.smash_t = 0.15
				v.hull.smash()


## What the sight is on: the first thing along the gun's line, out to
## `reach` - a wall, a hull, the ground, or an enemy soldier standing in it
## (men are no bodies a ray can strike: `Combat.man_on_line`). The gunner's
## sight is magnified, so a man far down the line is as easy to lay on as a
## near one. [where, what (an Entity or null)]
func _sight(from: Vector3, dir: Vector3, reach: float) -> Array:
	var v := _v
	var end := from + dir * reach
	var what: Entity = null
	var r := v.world.combat.ray(from, end, v.get_exclude())
	if not r.is_empty():
		end = r.position
		what = v.world.combat.ent_of(r.get("collider"))
	var man: Array = v.world.combat.man_on_line(from, dir, from.distance_to(end), v.team, ASSIST, SPREAD)
	if not man.is_empty():
		what = man[1]
		end = what.center_point()
	return [end, what]


## The triggers. The guns keep their own rates of fire and reloads; what a
## player adds is the choice of when, and at what.
func _fire(inp: PilotInput) -> void:
	var v := _v
	if inp.has(PilotInput.SMOKE):
		v.pop_smoke()
	var dir := v.pilot_aim_dir()
	var has_cannon := bool(v.vdef.get("cannon", false))
	var mg: String = v.vdef.get("mg", "")
	var gunship := v.base() == "attack_heli"
	if inp.has(PilotInput.FIRE):
		if v.vdef.has("art"):
			if v.artillery.salvo <= 0 and v.world.time >= v.arty_t and v.fire_queue.is_empty():
				v.fire_queue.append(v.pilot_fall_of_shot())
				v.world.stat("pilot_arty")
		elif has_cannon:
			if v.cannon_t <= 0.0:
				var from := v.barrel_tip()
				# (the round bursts on what the sight is on, a man in the open
				# included, rather than flying on through him)
				v._cannon_round(from, _sight(from, dir, 900.0)[0])
				v.cannon_t = v.cannon_interval()
				v.world.stat("pilot_cannon")
		elif mg != "":
			_mg(mg, dir)
	if inp.has(PilotInput.FIRE2):
		if gunship and int(v.vdef.get("rockets", 0)) > 0:
			if v.rockets.ready_in <= 0.0:
				var nose := Defs.dir_of(v.rotation.y)
				var from := v.position + Vector3(0, 1.2, 0)
				# (rockets go where the nose points, and fall where that line meets the ground)
				var fall: Vector3 = _sight(from, (nose + Vector3(0, tan(v.flight_pitch) - 0.08, 0)).normalized(), 220.0)[0]
				v.rockets.salvo(fall)
				v.world.stat("pilot_rockets")
		elif has_cannon and mg != "":
			_mg(mg, dir)
	if inp.has(PilotInput.MISSILE):
		_missile(dir)


## A machine gun laid by hand: the gunner has put the sight on the man
## himself, so a round goes where a crew's would if they'd laid it as well
## (`fire_bullet`'s odds are a crew's aim as well as the gun's spread), and
## out as far as his sight shows him men (`Vision.piloted_eyes`), the odds
## thinning with the range.
func _mg(mg: String, dir: Vector3) -> void:
	var v := _v
	if v.mg_t > 0.0:
		return
	var w: Dictionary = Defs.WEAPONS[mg]
	var muzzle := v.weapon_muzzle("mg")
	var seen := _sight(muzzle, dir, float(w.range) * Vision.PILOT_REACH_MG)
	var hit: Entity = seen[1]
	if hit != null and (hit.gone or not hit.is_hostile_to(v.team)):
		hit = null
	if hit is Soldier:
		v.world.stat("pilot_mg_on_man")
	v.world.combat.fire_bullet(v, muzzle, seen[0], hit, w, MG_ACC if hit is Soldier else 1.0)
	v.last_fire_t = v.world.time
	v.mg_t = float(w.interval)
	v.world.stat("pilot_mg")


## A guided missile needs something to guide on: the hostile vehicle (an
## aircraft, for a SAM), bunker or post nearest the sight line, close to it
## and in plain view.
func _missile(dir: Vector3) -> void:
	var v := _v
	var from := v.turret_pos()
	var best: Entity = null
	var best_off := 0.09
	var sam := v.sam_left > 0 and v.world.time > v.sam_t
	var atgm := v.atgm_left > 0 and v.world.time > v.atgm_t
	if not sam and not atgm:
		return
	var reach := maxf(float(v.vdef.get("sam_range", 160.0)) if sam else 0.0, float(v.vdef.get("atgm_range", 125.0)) if atgm else 0.0)
	var marks: Array = v.world.units_near(v.position, reach)
	marks.append_array(v.world.structures_near(v.position, reach))
	for e: Entity in marks:
		if e == v or e.gone or not e.is_hostile_to(v.team) or not e.visible_to_team(v.team):
			continue
		var air := e is Vehicle and (e as Vehicle).is_air() or e is Drone
		var ok := false
		if air:
			ok = sam
		elif atgm:
			ok = e is Vehicle or (e is Structure and (e as Structure).skind in [StructureKind.BUNKER, StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.AT_POST, StructureKind.WATCHTOWER])
		if not ok:
			continue
		var to := e.center_point() - from
		var d := to.length()
		if d < 22.0 or d > float(v.vdef.get("sam_range", 160.0) if air else v.vdef.get("atgm_range", 125.0)):
			continue
		var off := dir.angle_to(to)
		if off < best_off:
			best_off = off
			best = e
	v.pilot_lock = best
	if best == null:
		return
	if best is Vehicle and (best as Vehicle).is_air() or best is Drone:
		v.gunnery.launch("sam", best)
		v.sam_left -= 1
		v.sam_t = v.world.time + float((v.vdef.sam as Array)[1])
	else:
		v.gunnery.launch("atgm", best)
		v.atgm_left -= 1
		v.atgm_t = v.world.time + float((v.vdef.atgm as Array)[1])
	v.world.stat("pilot_missile")
