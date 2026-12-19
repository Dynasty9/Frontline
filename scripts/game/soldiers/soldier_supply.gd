class_name SoldierSupply
extends RefCounted
## Keeping his weapon fed: a man running low takes rounds off the dead beside
## him as he fights, and one nearly out goes looking for them - the nearest
## body with ammunition on it, else a forward ammo cache or the FOB - and
## comes back to his place once he's topped up (Soldier.resupply fills him).
## His task, ticked from Soldier.sim; the state lives on the Soldier.


static func scavenge(s: Soldier) -> void:
	if s.wdef.is_empty() or s.world.time < s.scav_t or int(s.wdef.ammo) >= 9000:
		return
	if s.total_ammo() >= int(s.wdef.ammo * 0.65):
		return
	s.scav_t = s.world.time + 1.5
	for o: Soldier in s.world.soldiers_near(s.position, 3.2):
		if o.life == Soldier.Life.DEAD and o.loot > 0:
			var need := int(s.wdef.ammo) - s.total_ammo()
			var take := mini(need, o.loot)
			o.loot -= take
			s.reserve += take
			s.out_said = false
			s.world.stat("scavenge")
			s.low_ammo_said = false
			if s.world.rng.randf() < 0.6:
				s.say(s._pick(Barks.SCAVENGE))
			if s.mag <= 0:
				s._start_reload()
			return


static func seek_resupply(s: Soldier) -> bool:
	if s.world.time < s.resupply_t:
		return false
	s.resupply_t = s.world.time + 6.0
	var best: Soldier = null
	var bd := 25.0
	for o: Soldier in s.world.soldiers_near(s.position, 25.0):
		if o.life == Soldier.Life.DEAD and o.loot > 0:
			var d := Defs.flat(o.position - s.position).length()
			if d < bd:
				bd = d
				best = o
	if best:
		s.task = SoldierTask.RESUPPLY
		s.world.stat("resupply_body")
		s.task_ent = best
		s.go_to(best.position, "task", 1)
		return true
	var f: Structure = s.world.rules.nearest_fob(s.team, s.position)
	var fd := Defs.flat(f.position - s.position).length() if f else INF
	# a forward ammo cache, if there's one nearer than the FOB
	var cache: Structure = null
	for st: Variant in s.world.structures_near(s.position, minf(fd, 70.0)):
		if st.skind == StructureKind.AMMO_CACHE and st.team == s.team and st.built and not st.gone:
			var d := Defs.flat(st.position - s.position).length()
			if d < fd:
				fd = d
				cache = st
	if cache:
		s.task = SoldierTask.RESUPPLY
		s.task_ent = cache
		s.go_to(cache.position + Defs.flat(s.position - cache.position).normalized() * 2.2 + Vector3(s.world.rng.randf_range(-1, 1), 0, s.world.rng.randf_range(-1, 1)), "task", 1)
		s.say("Back to the ammo cache!", true)
		s.world.stat("resupply_cache")
		return true
	if f and fd < 90.0:
		s.task = SoldierTask.RESUPPLY
		s.task_ent = f
		s.go_to(f.position + Vector3(s.world.rng.randf_range(-4, 4), 0, s.world.rng.randf_range(-4, 4)), "task", 1)
		s.say("Falling back for ammo!", true)
		s.world.stat("resupply_fob")
		return true
	return false


static func resupply_tick(s: Soldier, dt: float) -> void:
	var t := s.task_ent
	if t == null or t.gone:
		s.task = ""
		return
	if s._move_tick(dt, s._speed()):
		s._choose_act(true)
		return
	s.act = Soldier.Act.IDLE
	var ts := t as Soldier
	if ts:
		if ts.loot > 0:
			var take := mini(int(s.wdef.ammo) - s.total_ammo(), ts.loot)
			ts.loot -= take
			s.reserve += take
			s.say("Got ammo.")
		s._return_to_hold()
	elif s.total_ammo() >= int(s.wdef.ammo) - 5:
		s._return_to_hold()
