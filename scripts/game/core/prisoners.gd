class_name Prisoners
extends RefCounted
## Men who surrendered: who takes them, where they're marched, being freed by
## their friends, and the intel they give up as prisoners or under
## interrogation. Their state is on the Soldier (captor, prison_dest,
## intel_left, intel_t); Rules calls tick() and keeps take_prisoner,
## prisoner_arrived and prisoner_done for the soldiers.


static func tick(ru: Rules) -> void:
	for s in ru.world.soldiers:
		if s.gone:
			continue
		match s.life:
			Soldier.Life.SURRENDER:
				if not captor_ok(s):
					seek_captor(ru, s)
			Soldier.Life.CAPTIVE:
				if not captor_ok(s):
					s.captor = null
					s.life = Soldier.Life.SURRENDER
					s.stop_moving()
				else:
					due_intel(ru, s, 10.0, "march")
			Soldier.Life.HIDDEN:
				if s.hidden_reason == "interrogation" or s.hidden_reason == "held":
					due_intel(ru, s, 7.0, s.hidden_reason)


## A man who gave up with nobody holding him: freed if a friend is at his
## side, else the nearest enemy who can take him walks him off.
static func seek_captor(ru: Rules, s: Soldier) -> void:
	s.captor = null
	if friend_near(ru, s, 6.0):
		free_man(ru, s)
		return
	var c := find_captor(ru, s)
	if c == null:
		return
	if ru.world.mission != null and Defs.flat(prison_dest(ru, c.team, s.position).position - s.position).length() > 200.0:
		# in a mission the nearest FOB is likely the far end of the map:
		# nobody leaves the fight to walk him there; he sits it out
		return
	s.captor = c
	SoldierCaptivity.start_captor(c, s)


## A prisoner with something left to tell gives one piece every `gap` seconds.
static func due_intel(ru: Rules, s: Soldier, gap: float, how: String) -> void:
	if s.intel_left > 0 and ru.world.time > s.intel_t:
		s.intel_left -= 1
		s.intel_t = ru.world.time + gap
		give_intel(ru, s, how)


static func captor_ok(s: Soldier) -> bool:
	var c := s.captor
	return c != null and not c.gone and c.life == Soldier.Life.ALIVE and c.task == SoldierTask.CAPTOR and c.task_ent == s


static func friend_near(ru: Rules, s: Soldier, r: float) -> bool:
	for o in ru.world.soldiers_near(s.position, r):
		if o != s and o.team == s.team and o.life == Soldier.Life.ALIVE and not o.is_bearer():
			return true
	return false


static func find_captor(ru: Rules, s: Soldier) -> Soldier:
	var best: Soldier = null
	var bd := 35.0
	for o in ru.world.soldiers_near(s.position, 35.0):
		if o.team == s.team or o.team < 0 or o.life != Soldier.Life.ALIVE or o.task != "" or o.is_bearer() or o.wdef.is_empty():
			continue
		var d: float = Defs.flat(o.position - s.position).length()
		if d < bd:
			bd = d
			best = o
	return best


static func free_man(ru: Rules, s: Soldier) -> void:
	s.life = Soldier.Life.ALIVE
	s.act = Soldier.Act.IDLE
	s.wdef = Defs.WEAPONS.get(s.udef.weapon, {})
	if not s.wdef.is_empty():
		s.mag = int(s.wdef.mag)
		s.reserve = int(s.wdef.mag)
	s.say("Thanks! Get me out of here!", true)
	ru.world.stat("prisoner_freed")
	ru.world.send_msg(s.team, "info", "%s has been freed!" % s.sname, s.position)
	ru.rejoin_squad(s)


static func prison_dest(ru: Rules, team: int, pos: Vector3) -> Structure:
	var best: Structure = null
	var bd := 1e9
	for st in ru.world.owned_structures:
		if st.team != team or not st.built:
			continue
		var ok: bool = st.skind == StructureKind.FOB or (team == Defs.REBELS and st.skind == StructureKind.TUNNEL)
		if not ok:
			continue
		var d: float = Defs.flat(st.position - pos).length() - (40.0 if st.skind == StructureKind.TUNNEL else 0.0)
		if d < bd:
			bd = d
			best = st
	if best == null:
		best = ru.depots[team]
	return best


static func take(ru: Rules, p: Soldier, c: Soldier) -> void:
	ru.world.battle.prisoner(p, c)
	p.life = Soldier.Life.CAPTIVE
	ru.world.stat("prisoner_taken")
	p.captor = c
	var dest := prison_dest(ru, c.team, p.position)
	p.prison_dest = dest
	p.go_to(dest.position, "prison", 0)
	if c.team == Defs.ARMY:
		p.intel_left = 3
		p.intel_t = ru.world.time + 6.0
	ru.world.send_msg(c.team, "info", "%s took a prisoner. Escorting him to %s." % [c.sname, dest.display_name()], p.position)


static func arrived(ru: Rules, p: Soldier) -> void:
	var c := p.captor
	p.captor = null
	if c and not c.gone and c.task == SoldierTask.CAPTOR:
		c._return_to_hold()
	var dest := p.prison_dest
	if dest and dest.skind == StructureKind.TUNNEL:
		p.intel_left = 4
		p.intel_t = ru.world.time + 4.0
		p.hide_in("interrogation", 34.0, dest)
		ru.world.send_msg(dest.team, "intel", "Prisoner %s has been taken into the tunnels for interrogation." % p.sname)
	else:
		p.hide_in("held", 8.0 + p.intel_left * 10.0, dest)
	ru.world.send_msg(p.team, "alert", "%s has been taken prisoner by the enemy." % p.sname)


static func done(ru: Rules, p: Soldier) -> void:
	ru.world.despawn(p)


static func give_intel(ru: Rules, p: Soldier, mode: String) -> void:
	var about := p.team
	var to_team := 1 - p.team
	var facts := []
	var fl := ru.fobs(about)
	for f: Variant in fl:
		var n := 0
		for s in ru.world.soldiers_near(f.position, 25.0):
			if s.team == about and s.life == Soldier.Life.ALIVE:
				n += 1
		facts.append(["fob%d" % f.eid, "%s at %s has %d supply and %d men guarding it." % [f.display_name(), Defs.grid_ref(f.position), int(f.supply), n], f.position])
	for st in ru.world.owned_structures:
		if st.team != about or not st.built:
			continue
		var f := ru.nearest_fob(about, st.position)
		var where := ("%s of %s" % [Defs.compass(f.position, st.position), f.display_name()]) if f and Defs.flat(f.position - st.position).length() < 80.0 else ("at " + Defs.grid_ref(st.position))
		match st.skind:
			StructureKind.MG_NEST:
				facts.append(["mg%d" % st.eid, "There's an MG nest %s." % where, st.position])
			StructureKind.HMG_NEST:
				facts.append(["hm%d" % st.eid, "There's a .50 cal %s. Don't go near it." % where, st.position])
			StructureKind.MORTAR_PIT:
				facts.append(["mp%d" % st.eid, "Our mortars are dug in %s." % where, st.position])
			StructureKind.BUNKER:
				facts.append(["bk%d" % st.eid, "There's a bunker %s." % where, st.position])
			StructureKind.AT_POST:
				facts.append(["at%d" % st.eid, "An anti-tank post covers the approach %s." % where, st.position])
			StructureKind.TRENCH:
				facts.append(["tr%d" % st.eid, "The trenches are %s." % where, st.position])
			StructureKind.WATCHTOWER:
				facts.append(["wt%d" % st.eid, "We have a watchtower %s." % where, st.position])
			StructureKind.MINES:
				facts.append(["mn%d" % st.eid, "There are mines at %s. Watch your step." % Defs.grid_ref(st.position), st.position])
			StructureKind.TUNNEL:
				facts.append(["tn%d" % st.eid, "One of the tunnel entrances is at %s." % Defs.grid_ref(st.position), st.position])
			StructureKind.BARRACKS, StructureKind.FACTORY:
				if not st.queue.is_empty():
					facts.append(["pq%d_%s" % [st.eid, st.queue[0].item], "They're making %s at the %s %s." % [Defs.item_name(String(st.queue[0].item)), st.display_name().to_lower(), where], st.position])
			StructureKind.MEDIC_TENT:
				facts.append(["mt%d" % st.eid, "Our medic tent is %s." % where, st.position])
	for f: Variant in fl:
		if f.truck and not f.truck.gone:
			facts.append(["tr%d" % f.truck.eid, "A supply truck is driving to %s right now. It's at %s." % [f.display_name(), Defs.grid_ref(f.truck.position)], f.truck.position])
	for tn: Variant in ru.towns(about):
		facts.append(["tn%d" % tn.eid, "We hold %s. There's %d supply in the dump there." % [tn.sname, int(tn.supply)], tn.zone_c])
		if tn.truck and not tn.truck.gone:
			facts.append(["tt%d" % tn.truck.eid, "A truck is bringing supply from %s. It's at %s." % [tn.sname, Defs.grid_ref(tn.truck.position)], tn.truck.position])
	var men := 0
	var veh := 0
	for s in ru.world.soldiers:
		if s.team == about and s.life == Soldier.Life.ALIVE and not s.is_bearer():
			men += 1
	for v in ru.world.vehicles:
		if v.team == about and v.vkind != "truck":
			veh += 1
	facts.append(["army", "We've only got about %d men and %d vehicles left." % [men, veh], null])
	for c: Variant in ru.world.commanders:
		if c.team == about and c.attack_target and not c.attack_target.gone:
			facts.append(["plan%d" % c.attack_target.eid, "They're planning to hit %s." % c.attack_target.display_name(), c.attack_target.position])
	var given: Array = p.get_meta("given", [])
	var pool := []
	for fct: Variant in facts:
		if not fct[0] in given:
			pool.append(fct)
	if pool.is_empty():
		pool = facts
	var pick: Array = pool[ru.world.rng.randi() % pool.size()]
	ru.world.stat("intel")
	given.append(pick[0])
	p.set_meta("given", given)
	var openers := ["Okay, okay! ", "Please... ", "I'll talk! ", "Fine. ", "Don't hurt me! ", ""]
	var tag := "Interrogation" if mode == "interrogation" else "Prisoner"
	ru.world.send_msg(to_team, "intel", "[%s] %s: \"%s%s\"" % [tag, p.sname, openers[ru.world.rng.randi() % openers.size()], pick[1]], pick[2])
