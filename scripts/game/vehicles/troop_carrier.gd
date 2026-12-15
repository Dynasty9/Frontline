class_name TroopCarrier
extends RefCounted
## (host) The men a vehicle carries in the back (Vehicle.passengers): climbing
## in, a fresh section filling the compartment, and the ramp going down, all
## of them or some, behind it (over the side and up the beach from a boat),
## then off to assault or defend; and when to do that on its own.

var _v: Vehicle
var _check_t := 0.0  # until it next looks whether to put them out


func _init(v: Vehicle) -> void:
	_v = v


## A soldier climbs in (he's hidden inside until it dismounts him).
func board(s: Soldier) -> bool:
	var v := _v
	if v.seats_free() <= 0 or (v.is_heli() and (v.position.y - v.world.ground_y(v.position)) > 1.0) or v.gone:
		return false
	v.passengers.append(s)
	s.riding = v
	s.hide_in("vehicle", 9999.0, null)
	v.world.stat("boarded")
	v._pax_changed()
	return true


## Fill the troop compartment with a fresh squad (IFVs and APCs come with one).
func embark_new_squad() -> void:
	var v := _v
	var key := String(v.vdef.get("carry", ""))
	if key == "" or not Defs.SQUADS.has(key):
		return
	var sq: Squad = v.world.rules.spawn_squad(key, v.team, v.owner_peer, v.position)
	for s in sq.members:
		v.passengers.append(s)
		s.riding = v
		s.hide_in("vehicle", 9999.0, null)
	v._pax_changed()


## The bank or beach a boat is lying off (within reach of wading), or INF.
func shore_near() -> Vector3:
	var v := _v
	var s := v.world.nav.nearest_walkable(v.position)
	return s if Defs.flat(s - v.position).length() < 15.0 else Vector3.INF


## Ramp down: the section piles out behind the vehicle and goes to work.
## The player can drop only some of them: `n` men (the last in, so a squad's
## leader stays with the rest of it), or squad `sid`; the rest stay aboard
## until they're dismounted too, or it moves on and stops again.
func dismount(n := 0, sid := 0) -> void:
	var v := _v
	if v.passengers.is_empty():
		return
	var out := []
	for s: Variant in v.passengers:
		if is_instance_valid(s) and not s.gone and s.life == Soldier.Life.HIDDEN and (sid == 0 or s.sid == sid):
			out.append(s)
	if n > 0 and n < out.size():
		out = out.slice(out.size() - n)
	if out.is_empty():
		return
	var partial := out.size() < v.passengers.size()
	var back := -Defs.dir_of(v.rotation.y)
	var side := back.cross(Vector3.UP)
	if v.is_boat():
		# over the side and up the beach
		var shore := shore_near()
		if shore == Vector3.INF:
			return
		var up := Defs.flat(shore - v.position).normalized()
		back = up
		side = up.cross(Vector3.UP)
	var sqs := []
	var i := 0
	for s: Variant in out:
		s.riding = null
		var at := v.position + back * 3.6 + side * (i - 1.5) * 1.3
		if v.is_boat():
			at = v.world.nav.nearest_walkable(shore_near() + side * (i - 1.5) * 1.3)
		s.unhide(at)
		v.passengers.erase(s)
		if s.squad and not s.squad in sqs:
			sqs.append(s.squad)
		i += 1
	# (men who died aboard, or were freed, go from the list too)
	for s: Variant in v.passengers.duplicate():
		if not is_instance_valid(s) or s.gone or s.life != Soldier.Life.HIDDEN:
			v.passengers.erase(s)
	v.keep_aboard = partial and not v.passengers.is_empty()
	v._pax_changed()
	v.world.stat("dismount_part" if partial else "dismount")
	var fwd := Defs.dir_of(v.rotation.y)
	for sq: Variant in sqs:
		var lead: Soldier = sq.get_leader()
		if lead:
			if partial:
				lead.say("Dismount! You lot, with me!" if v.team == 0 else "Out! You, you, with me!", true)
			else:
				lead.say("Dismount! Go, go, go!" if v.team == 0 else "Out! Everybody out!", true)
		if (v.assault or v.is_boat()) and v.assault_dest != Vector3.INF:
			sq.order_assault(v.assault_dest, fwd)
		else:
			sq.order_defend(v.position + fwd * 8.0, fwd)


## Whether to put the men out now: where it was going, with the enemy close
## on an assault, or badly hit (a boat: beached at the end of a trip).
func check(dt: float) -> void:
	var v := _v
	if v.passengers.is_empty() or v.base() == "lift_heli":
		return
	_check_t -= dt
	if _check_t > 0.0:
		return
	_check_t = 0.5
	if v.is_boat():
		# boats put their men ashore where they stop by a bank or a beach -
		# at the end of a trip, not the moment they've climbed aboard
		if v.coxswain.landing and v.path_i >= v.path.size() and absf(v.speed) < 0.8 and shore_near() != Vector3.INF:
			v.coxswain.landing = false
			dismount()
		return
	var arrived := v.path_i >= v.path.size() and v.speed < 0.6
	var close := false
	if v.assault:
		for e: Variant in v.world.units_near(v.position, 70.0):
			if e.team != v.team and e.team >= 0 and e.visible_to_team(v.team) and (not (e is Soldier) or e.life == Soldier.Life.ALIVE):
				close = true
				break
	if v.hp < v.max_hp * 0.4 or (not v.keep_aboard and (arrived or close)):
		dismount()
