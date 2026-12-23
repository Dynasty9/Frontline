class_name VehicleGunnery
extends RefCounted
## (host) A crew working their vehicle's weapons: looking round for the best
## thing to shoot at (scan), then the main gun, the machine gun and the guided
## missiles each on what's in the sights when they're ready (fire_tick). The
## turret laying it on the target (Vehicle._turret_tick) and the main gun
## itself (Vehicle._fire_cannon) stay on Vehicle.

const SCAN_RAYS := 8
const SCAN_BLOCKED_HOLD := 1.0
const STRUCTURE_REACH := 55.0  # (m) how far off it looks for a building to shell
const NOT_SHELLED := [StructureKind.MINES, StructureKind.WIRE, StructureKind.TANK_TRAP, StructureKind.TRENCH,
		StructureKind.CAMO_NET, StructureKind.HESCO, StructureKind.BARRICADE]

var _v: Vehicle
## (scratch for scan, kept to spare an allocation each look round)
var _scan_cands: Array[Entity] = []
## What scan found hidden, and until when it passes them over: eid -> time.
var _scan_blocked := {}
var _seen_score := -1e9  # (_first_seen) the score of the one it found


func _init(v: Vehicle) -> void:
	_v = v


func scan() -> void:
	var veh := _v
	if veh.vdef.has("radar"):
		# a missile launcher under its own radar: aircraft are all it looks for
		veh.target = AirDefence.of(veh.world).radar_scan(veh)
		_report_self()
		return
	var eye := veh.turret_pos()
	var ex := veh.get_exclude()
	# The crew score everything in sight range first, then look at them best
	# first: the first one they can actually see is the one they'd have picked
	# had they looked at every one in turn (the highest score, the earliest
	# found on a tie), and the ones they'd never have chosen cost no sight
	# line. A crew looks at a handful a time (SCAN_RAYS), as a soldier does;
	# one that something was in the way of a moment ago they pass over until
	# it's worth another look (SCAN_BLOCKED_HOLD), so the next look round
	# gets to the ones further down. In a crowded fight most are hidden:
	# they cost a ray each, at every look, every half second.
	var scores := PackedFloat64Array()
	var cands := _candidates(scores)
	var best := _first_seen(cands, scores, eye, ex)
	var bs := _seen_score
	cands.clear()
	if veh.vdef.get("aa", false) or veh.sam_left > 0:
		# a transport on its drop run (Paradrop): slow, low and full of men
		var plane := Paradrop.plane_for(veh, eye, ex, float(veh.vdef.get("sam_range", 160.0)) if veh.sam_left > 0 else 105.0)
		if plane != null and 160.0 - Defs.flat(plane.position - veh.position).length() > bs:
			best = plane
	if best == null and veh.vdef.cannon:
		best = _structure_target(eye)
	if veh.forced_target and not veh.forced_target.gone:
		var fd := Defs.flat(veh.forced_target.position - veh.position).length()
		if fd < 75.0:
			best = veh.forced_target
	var best_v := best as Vehicle
	if (best_v == null or not best_v.is_air()) and (veh.sam_left > 0 or veh.vdef.get("aa", false)) and not veh.is_air():
		# nothing flying near: an anti-aircraft crew looks up for a jet or a gunship overhead
		var sortie := AirDefence.of(veh.world).sortie_for(veh)
		if sortie != null:
			best = sortie
	veh.target = best
	_report_self()


## Everything in sight range it might shoot at, each scored for how much
## the crew want it (`scores`, filled in alongside).
func _candidates(scores: PackedFloat64Array) -> Array[Entity]:
	var veh := _v
	var sight := float(veh.vdef.get("sight", 50.0))
	var night := 1.0 if veh.is_air() else Vision.night_share(veh.world, veh.team, true)
	var night_r := sight * night
	var shoots_air: bool = veh.vdef.get("aa", false) or veh.sam_left > 0
	var heavy_mg: bool = Defs.WEAPONS.get(String(veh.vdef.get("mg", "")), {}).get("ap", false)
	var vs_vehicle := 110.0 if veh.vdef.cannon else (70.0 if veh.base() == "attack_heli" else 40.0)
	var prio: int = veh.prio
	var armour_by := 80.0 if prio == Vehicle.Prio.ARMOUR else (-60.0 if prio == Vehicle.Prio.INFANTRY else 0.0)
	var men_by := 70.0 if prio == Vehicle.Prio.INFANTRY else (-30.0 if prio == Vehicle.Prio.ARMOUR else 0.0)
	var at := veh.position
	var target: Entity = veh.target if is_instance_valid(veh.target) else null
	var found := veh.world.units_near(at, maxf(72.0, sight + 20.0), veh.team)
	var cands: Array[Entity] = _scan_cands
	cands.clear()
	for e: Entity in found:
		if e.team < 0:
			continue
		var off := e.position - at
		off.y = 0.0
		var d := off.length()
		var sc := 0.0
		var s := e as Soldier
		if s != null:
			if s.life != Soldier.Life.ALIVE:
				continue
			if d > night_r and night < 1.0 and not veh.world.rules.seen_in_dark(e):
				continue  # at night the thermal sight finds a man only so far, unless he's lit or firing
			sc = 50.0 - d
			if s.rockets > 0:
				sc += 25.0
			sc += men_by
		else:
			var v := e as Vehicle
			if not v.is_air():
				sc = vs_vehicle - d + armour_by
			elif shoots_air:
				sc = 160.0 - d
			elif heavy_mg:
				sc = 20.0 - d  # a heavy MG or a cannon will have a go at a helicopter
			else:
				continue
		if e == target:
			sc += 8.0
		cands.append(e)
		scores.append(sc)
	return cands


## The best of `cands` the crew can actually see from `eye`, a few sight
## lines at a time (see scan): null if none. Its score is left in _seen_score
## (-1e9 with none).
func _first_seen(cands: Array[Entity], scores: PackedFloat64Array, eye: Vector3, ex: Array) -> Entity:
	var veh := _v
	var best: Entity = null
	var bs := -1e9
	var rays := 0
	var now := veh.world.time
	if _scan_blocked.size() > 96:
		for k: int in _scan_blocked.keys():
			if float(_scan_blocked[k]) <= now:
				_scan_blocked.erase(k)
	# (best score first, and of those that score the same the earliest found)
	var ranked := scores.duplicate()
	ranked.sort()
	for n in range(ranked.size() - 1, -1, -1):
		if rays >= SCAN_RAYS:
			break
		var top_sc := ranked[n]
		if top_sc <= bs:
			break
		var top := scores.find(top_sc)
		scores[top] = -INF
		var e: Entity = cands[top]
		if e != veh.target and float(_scan_blocked.get(e.eid, -1.0)) > now:
			continue  # (looked at a moment ago, and something was in the way)
		rays += 1
		if veh.world.combat.can_see_from(eye, e, ex):
			bs = top_sc
			best = e
			_scan_blocked.erase(e.eid)
			break
		_scan_blocked[e.eid] = now + SCAN_BLOCKED_HOLD
	_seen_score = bs
	return best


## (a gun) An enemy building in sight to shell: null if none.
func _structure_target(eye: Vector3) -> Entity:
	var veh := _v
	if not _enemy_building_near():
		return null
	for st in StructureSearch.near(veh.world, veh.position, STRUCTURE_REACH):
		if _shells(st) and veh.world.combat.sees_structure(eye, st):
			return st
	return null


## Is any building this gun would shell in its reach? (Nearly always none is,
## and the enemy's buildings are a short list, where the town round it is
## hundreds of houses, walls and trees.)
func _enemy_building_near() -> bool:
	var at := _v.position
	for st in _v.world.owned_structures:
		if st.team != _v.team and Defs.flat(st.position - at).length() <= STRUCTURE_REACH + st.radius and _shells(st):
			return true
	return false


## An enemy building known to its side and worth a shell. (An HQ can't be shot
## down, only overrun: a gun that shelled it would shell it for ever. A wrecked
## FOB it carries on at, to raze it.)
func _shells(st: Structure) -> bool:
	return (st.team >= 0 and st.team != _v.team and not st.indestructible and st.is_player_building()
			and not st.skind in NOT_SHELLED and st.visible_to_team(_v.team))


## Enemy infantry close by know it's there (their squads are told).
func _report_self() -> void:
	# (each squad once: a report says no more for coming from two of its men)
	for squad in _v.world.enemy_squads_near(_v.position, 30.0, _v.team):
		if squad.team >= 0:
			squad.report(_v)


func fire_tick() -> void:
	var veh := _v
	if not veh._target_ok():
		return
	if not veh.may_engage(veh.target):
		if veh.world.time > float(veh.bt_cd.get("held", 0.0)):
			veh.bt_cd["held"] = veh.world.time + 2.0
			veh.world.stat("veh_held_fire")
		return
	var err := veh._aim_err()
	var dist := Defs.flat(veh.target.position - veh.position).length()
	if _try_missiles(err, dist):
		return
	if veh.vdef.cannon and veh.cannon_t <= 0.0 and err < 0.05 and (veh.base() != "tank" or veh._aim_time >= 0.3):
		var worth := veh.target is Vehicle or veh.target is Structure
		var ts := veh.target as Soldier
		if ts != null:
			var n := 0
			for o in veh.world.soldiers_near(ts.position, 5.0):
				if o.team == ts.team and o.life == Soldier.Life.ALIVE:
					n += 1
			worth = n >= 2 or ts.rockets > 0 or ts.mounted != null or veh.world.rng.randf() < 0.25
			if veh.prio != Vehicle.Prio.AUTO:
				# infantry first: high explosive on any of them; armour first: the
				# main gun is saved for vehicles (the machine gun takes the men)
				worth = veh.prio == Vehicle.Prio.INFANTRY or (worth and (ts.rockets > 0 or ts.mounted != null))
		if worth:
			veh._fire_cannon()
			veh.cannon_t = veh.cannon_interval()
			return
	var mg: String = veh.vdef.mg
	var gs := veh.base() == "attack_heli"
	var tv := veh.target as Vehicle
	var mg_range := 70.0 if not (gs or veh.base() == "spaa" or AirDefence.flies(veh.target)) else 105.0
	if mg != "" and veh.mg_t <= 0.0 and err < 0.15 and dist < mg_range and not (veh.target is Structure and not gs) and not (tv != null and veh.vdef.armor >= 2 and tv.vdef.armor >= 2 and mg != "chaingun"):
		var w: Dictionary = Defs.WEAPONS[mg]
		if veh.mg_burst <= 0:
			veh.mg_burst = veh.world.rng.randi_range(w.burst.x, w.burst.y)
		veh.mg_burst -= 1
		var muzzle := veh.weapon_muzzle("mg")
		var aim: Vector3 = veh.target.exposed_points()[0] if veh.target is Soldier else veh.target.center_point()
		veh.world.combat.fire_bullet(veh, muzzle, aim, veh.target, w, 1.0)
		veh.last_fire_t = veh.world.time
		veh.mg_t = float(w.interval) if veh.mg_burst > 0 else veh.world.rng.randf_range(0.6, 1.3)


## Guided missiles: an ATGM at armour or a bunker, a SAM at anything flying.
func _try_missiles(err: float, dist: float) -> bool:
	var veh := _v
	if AirDefence.flies(veh.target):
		if veh.sam_left > 0 and veh.world.time > veh.sam_t and AirDefence.may_launch(veh, dist, err):
			launch("sam", veh.target)
			veh.sam_left -= 1
			veh.sam_t = veh.world.time + float((veh.vdef.sam as Array)[1])
			return true
		return false
	if veh.atgm_left > 0 and veh.world.time > veh.atgm_t and err < 0.4 and dist > 22.0 and dist < float(veh.vdef.get("atgm_range", 125.0)):
		var tst := veh.target as Structure
		var worth: bool = veh.target is Vehicle or (tst != null and tst.skind in [StructureKind.BUNKER, StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.AT_POST, StructureKind.WATCHTOWER])
		if worth:
			launch("atgm", veh.target)
			veh.atgm_left -= 1
			veh.atgm_t = veh.world.time + float((veh.vdef.atgm as Array)[1])
			return true
	return false


func launch(kind: String, t: Entity) -> void:
	var veh := _v
	var fwd := Defs.dir_of(veh.rotation.y + veh.turret_yaw)
	var from := veh.turret_pos() + fwd * 1.0 + Vector3(0, 0.45, 0)
	var aim := t.center_point()
	var mk := String(veh.vdef.get("sam_seeker", "")) if kind == "sam" else ""
	var md: Dictionary = AirDefence.missile(mk) if kind == "sam" else {}
	var v := ((aim - from).normalized() + Vector3(0, 0.3 if kind == "atgm" else 0.5, 0)).normalized() * (26.0 if kind == "atgm" else float(md.eject))
	var mouth := veh.pack_mouth() if kind == "sam" else []
	if not mouth.is_empty():
		# out of its canister the way the pack points, then it turns for the target
		from = mouth[0]
		v = (mouth[1] as Vector3) * float(md.eject)
	veh.world.spawn("projectile", {"ptype": kind, "team": veh.team, "pos": from, "vel": v, "thrower": veh.eid, "tgt": t.eid, "target": aim, "mk": mk})
	if kind == "sam" and float(md.ignite) > 0.0:
		# thrown out cold: no flame at the launcher (the missile shows its own puff of gas)
		veh.world.fx_event([Fx.SOUND, "thud", from])
	else:
		veh.world.fx_event([Fx.LAUNCH, from, v.normalized()])
		if not mouth.is_empty():
			# a canister's motor blows out of its back end, onto the blast plate
			veh.world.fx_event([Fx.LAUNCH, from - v.normalized() * (float(md.len) + 0.5), -v.normalized()])
	veh.world.stat("veh_" + kind)
	veh.last_fire_t = veh.world.time
