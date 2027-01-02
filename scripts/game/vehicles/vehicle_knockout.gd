class_name VehicleKnockout
extends RefCounted
## (server) A vehicle knocked out: the squad that did it learns from it, a
## load on the sling falls and men on the ropes drop, a boat founders, a
## helicopter in the air goes down (HeliCrash), and anything else is left a
## burnt-out wreck where it died (thrown by the blast that killed it), with
## whoever was inside scrambling out and the crew bailing out to crew another.

var _v: Vehicle


func _init(v: Vehicle) -> void:
	_v = v


## It's been knocked out: what becomes of it and of everyone with it.
func destroyed() -> void:
	var v := _v
	v.on_fire = false
	v.world.stat("vehicle_destroyed")
	if v.world.battle:
		v.world.battle.vehicle_destroyed(v)
	# the squad whose man knocked it out learns from it
	if v.hit_by.size() > 3 and int(v.hit_by[1]) != v.team and int(v.hit_by[3]) > 0:
		var killer := v.world.entity(int(v.hit_by[3])) as Soldier
		if killer and killer.squad != null:
			Veterancy.gain(killer.squad, Veterancy.XP_VEHICLE)
	if is_instance_valid(v.sling_cargo) and not v.sling_cargo.gone:
		var load_v := v.sling_cargo
		v.sling_cargo = null
		SlingLoad.drop(load_v)
	v.fast_rope.cut()
	if is_instance_valid(v.slung_by):
		v.slung_by.sling_cargo = null
		v.slung_by.sling_eid = 0
	if v.is_boat():
		v._sink()
		return
	if v.base() == "supply":
		v.world.rules.truck_lost(v)
	else:
		v.world.send_msg(v.team, "alert", "%s destroyed at %s." % [v.display_name(), Defs.grid_ref(v.position)], v.position)
	if v.is_heli():
		v.world.send_msg(v.team, "alert", "%s shot down at %s!" % [v.display_name(), Defs.grid_ref(v.position)], v.position)
		v.world.send_msg(1 - v.team, "info", "Enemy %s shot down!" % v.display_name().to_lower(), v.position)
		if v.flight and v.position.y - maxf(0.0, v.world.ground_y(v.position)) > 2.5:
			v.crash.begin()
			return
	wreck_out()


## What's left of her: whoever was inside scrambles out of the burning wreck
## (not all of them: the men who knocked it out get the ones who don't), the
## fuel goes up, and the burnt-out hull stays where she died. `hard` is how
## hard a helicopter hit the ground (0 for one destroyed sitting on it, up to
## 1.5 for a spin-in): it decides who walks away and what's hurt under her.
func wreck_out(hard := 0.0) -> void:
	var v := _v
	var heli := v.is_heli()
	var was: Array = v.world.battle.blame_hit(v.hit_by) if v.world.battle else []
	for s: Variant in v._aboard():
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN:
			s.riding = null
			s.unhide(v.position + Vector3(v.world.rng.randf_range(-2.5, 2.5), 0, v.world.rng.randf_range(-2.5, 2.5)))
			s.take_damage(v.world.rng.randf_range(30.0, 150.0) * ((0.5 + hard) if heli else 1.0), null, Vector3.UP, "explosion")
	v.passengers.clear()
	v.rider = null
	var ground := Vector3(v.position.x, v.world.ground_y(v.position), v.position.z)
	if heli and hard > 0.0 and v.world.combat:
		# she comes down on whatever's under her, and her fuel goes up
		v.world.combat._explode(ground + Vector3(0, 0.6, 0), {"dmg": 90.0 + 60.0 * hard, "radius": 4.0 + 2.5 * hard, "fling": 9.0, "at": 60.0,
			"team": v.team, "size": 1.6 + 0.6 * hard, "vfx": "fuel", "struct_mult": 1.5})
	elif v.is_tracked() and v.weight() >= 2:
		v.world.fx_event(Fx.tank_knockout(v.to_global(Vector3(0, 1.6, 1.2))))
	else:
		v.world.fx_event([Fx.EXPLODE, v.position + Vector3(0, 1.0, 0), 2.0, "fuel"])
	if v.world.battle:
		v.world.battle.end_blame(was)
	if v.world.fires and not v.is_boat():
		# her tanks split and the fuel runs out burning into the grass round her
		v.world.fires.fuel_spill(ground, 1.0 + (0.6 * hard if heli else 0.25 * v.weight()))
	v.world.fx_event([Fx.DEBRIS, v.position + Vector3(0, 1.5, 0), Color(0.15, 0.15, 0.14), 24 if heli else 16])
	for s in v.world.soldiers_near(v.position, 7.0):
		s.flinch_from(v.position, Defs.flat(s.position - v.position).length(), 7.0)
	var p := Vector3(v.position.x, 0.0, v.position.z)
	var y := v.rotation.y
	var hs := v._hull_size()
	var props := {"skind": "wreck", "pos": p, "yaw": y, "vk": v.vkind, "size": Vector3(hs.x, maxf(hs.y, 1.2), hs.z),
		"variant": 9 if heli else (6 if v.weight() >= 2 else 8)}
	# every wreck is built in its own paint and burnt out over it (Structure._ruin)
	props["wreck_finish"] = {"team": v.team, "seed": v.eid, "since": v.world.time}
	if heli:
		# a helicopter's wreck lies where she hit, on her side after a spin-in,
		# in her own paint with the fire's soot spreading over it (and broken
		# up: WreckModel.break_up)
		props["tilt"] = v.crash.tilt if v.crashing != 0 else Vector2(v.world.rng.randf_range(-0.04, 0.04), v.world.rng.randf_range(-0.06, 0.06))
	else:
		var plan := _toss_plan(p, y)
		if v.has_tank_model():
			props["bent_skirts"] = v.bent_skirts
			props["wreck_turret_yaw"] = v.turret_yaw
		if (v.has_tank_model() or String(v.vdef.get("cat", "")) == "armour") and bool(v.vdef.get("cannon", false)):
			# A hit that sets her ammunition off lifts the turret clean off its
			# ring and throws it down beside her (WreckModel.blow_turret): the
			# harder she was hit, the likelier.
			var odds := 0.15 + 0.45 * clampf(-v.hp / maxf(v.max_hp, 1.0), 0.0, 1.0)
			if v.brew_up_next > 0 or (v.brew_up_next == 0 and v.world.rng.randf() < odds):
				props["turret_off"] = true
				v.world.stat("turret_blown_off")
				v.world.fx_event([Fx.EXPLODE, v.position + Vector3(0, hs.y + 0.4, 0), 2.2, "fuel"])
			v.brew_up_next = 0
		props["pos"] = plan[0]
		props["yaw"] = plan[1]
		props["tilt"] = plan[2]
		if (plan[3] as Vector3).length() > 0.3:
			props["toss"] = [v.position, y, plan[3], plan[4]]
	props.merge(v.wreck_as, true)
	_bail_out(-v.hp)
	var w := v.world
	v.world.despawn(v)
	var wst := w.spawn("structure", props) as Structure
	if props.has("toss"):
		w.get_tree().create_timer(3.0).timeout.connect(wst.finish_toss)


## The crew - those who live through it - bail out of the hatches, burnt and
## shaken, and run for the nearest FOB to crew another (Tactics.crew_tick).
## A catastrophic kill (ammunition going up) leaves few.
func _bail_out(overkill: float) -> void:
	var v := _v
	if v.is_heli() or v.is_auto() or v.base() in ["supply", "uav", "ugv", "attack_heli", "lift_heli", "boat"]:
		return
	var n: int = int(v.vdef.get("crew", {"tank": 3, "afv": 3, "car": 2, "spaa": 2}.get(v.base(), 2)))
	var p_live := 0.2 if overkill > v.max_hp * 0.35 else 0.6
	var sq: Squad = null
	for i in n:
		if v.world.rng.randf() > p_live:
			continue
		if sq == null:
			sq = v.world.new_squad(v.team, v.owner_peer, "crew" if v.team == 0 else "r_crew")
		var off := Defs.dir_of(v.rotation.y + PI * 0.5) * (1.7 if i % 2 == 0 else -1.7) + Defs.dir_of(v.rotation.y) * (i - 1) * 1.3
		var sp := v.world.nav.nearest_walkable(v.position + off)
		var s: Soldier = v.world.spawn("soldier", {"utype": "crewman" if v.team == 0 else "r_crewman", "team": v.team, "owner": v.owner_peer, "pos": sp,
			"yaw": v.rotation.y, "squad": sq.sid, "name": v.world.rules.random_name(v.team)})
		sq.add(s)
		s.hp = s.max_hp * v.world.rng.randf_range(0.35, 0.85)  # burnt, cut, concussed
	if sq == null:
		v.world.stat("crew_lost")
		return
	sq.order_pos = v.position
	sq.bt_cd["refund"] = int(float(v.vdef.get("cost", 0)) * 0.12 * sq.members.size() / maxf(1.0, n))
	sq.bt_cd["crew_n"] = sq.order_n
	(sq.members[0] as Soldier).say("Bail out! Bail out!" if v.team == 0 else "Out! Get out, it's burning!", true)
	if not v.is_auto():
		v.world.send_msg(v.team, "alert", "%s crew bailed out - %d of %d made it." % [v.display_name(), sq.members.size(), n], v.position)
	v.world.stat("crew_bailout")
	Tactics.crew_tick(sq)


## How a blast moves this kind of vehicle: [shove (m/s per unit of blast),
## launch speed range, throw speed range, chance of landing on its side or roof].
func toss_class() -> Array:
	var v := _v
	match v.weight():
		2:
			return [0.3, Vector2(0.8, 2.2), Vector2(0.2, 0.8), 0.0]
		1:
			return [0.9, Vector2(1.5, 4.5), Vector2(0.5, 2.5), 0.15]
	return [2.2, Vector2(3.0, 9.0), Vector2(2.0, 6.0), 0.45]


## Whether her hull, come to rest at `at`, would lie in another vehicle's.
func _lands_on_a_vehicle(at: Vector3, yaw: float) -> bool:
	var v := _v
	var size := v._hull_size()
	var half := Vector2(size.x, size.z) * 0.5
	for o: Vehicle in v.world.vehicles_near(at, half.length() + 8.0):
		if o == v or o.gone or not o.in_the_way():
			continue
		var other := o._hull_size()
		if Defs.obb_depth(Vector2(at.x, at.z), half, yaw, Vector2(o.position.x, o.position.z), Vector2(other.x, other.z) * 0.5, o.rotation.y) > HullContact.GRAZE:
			return true
	return false


## Where the wreck ends up and how it gets there: [pos, yaw, tilt (pitch, roll),
## launch velocity, spin]. Killed by a blast it's thrown away from it - a pickup
## can land on its side or its roof; killed otherwise it just stops.
func _toss_plan(p: Vector3, y: float) -> Array:
	var v := _v
	var rng := v.world.rng
	if v.last_blast.is_empty() or v.world.time - float(v.last_blast[2]) > 0.6:
		return [p, y, Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.04, 0.04)), Vector3.ZERO, Vector3.ZERO]
	var cls := toss_class()
	var bp: Vector3 = v.last_blast[0]
	var bsize: float = v.last_blast[1]
	var away := Defs.flat(p - bp)
	var dist := away.length()
	away = away.normalized() if dist > 0.1 else Defs.dir_of(rng.randf() * TAU)
	var pw := clampf(bsize * (1.0 - dist / (5.0 + bsize * 3.0)) / 2.6, 0.12, 1.0)
	var up: float = lerpf((cls[1] as Vector2).x, (cls[1] as Vector2).y, pw)
	var out: float = lerpf((cls[2] as Vector2).x, (cls[2] as Vector2).y, pw)
	var t_air := 2.0 * up / 19.6
	var dest := p + away * out * t_air
	if not Defs.in_map(dest, 4.0) or not v.world.nav.walkable(dest):
		dest = p
	var pitch := rng.randf_range(-0.06, 0.06)
	var roll := rng.randf_range(-0.07, 0.07)
	var r := rng.randf()
	var flip := float(cls[3]) * pw
	if r < flip:
		roll = PI
	elif r < flip * 2.0:
		roll = PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
	var dyaw := rng.randf_range(-1.0, 1.0) * pw
	# (it comes down short of a vehicle standing there, not in the middle of it)
	for part: float in [1.0, 0.5, 0.0]:
		var at := p.lerp(dest, part)
		if part == 0.0 or not _lands_on_a_vehicle(at, y + dyaw * part):
			dest = at
			dyaw *= part
			out *= part
			break
	var axis := away.cross(Vector3.UP).normalized()
	var spin := -axis * (absf(roll) + 0.6) / maxf(t_air, 0.35) + Vector3.UP * dyaw / maxf(t_air, 0.35)
	return [dest, y + dyaw, Vector2(pitch, roll), away * out + Vector3.UP * up, spin]
