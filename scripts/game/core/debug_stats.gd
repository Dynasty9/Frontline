class_name DebugStats
extends RefCounted
## The state summary --stats prints every few seconds and at the end
## (World.debug_stats): each side's men by state and whose they are, vehicles,
## supply, buildings and squads' nerve, the village animals, the behaviour
## counters; with settings "debug" every unit, with "debug_trucks" the supply
## runs.


static func text(w: World) -> String:
	var c := [{}, {}]
	var own := [{}, {}]  # whose soldiers: a player's peer id, or "ai"
	for s in w.soldiers:
		if s.team < 0 or s.team > 1:
			continue
		var k: String = Soldier.Life.keys()[s.life]
		c[s.team][k] = int(c[s.team].get(k, 0)) + 1
		var o := str(s.owner_peer) if s.owner_peer > 0 else "ai"
		own[s.team][o] = int(own[s.team].get(o, 0)) + 1
	var out := "t=%.0f ents=%d" % [w.time, w.entities.size()]
	for t in 2:
		out += _side(w, t, c[t], own[t])
	if not w.pets.is_empty():
		out += _pets(w)
	out += "\n   events=%s" % str(w.stats)
	if w.settings.get("debug", false):
		out += _units(w)
	if w.settings.get("debug_trucks", false):
		out += _supply_runs(w)
	if w.atmo and w.atmo.air:
		out += "\n " + w.atmo.air.stats_text()
	return out


## Side t: its men by state (c) and by whose they are (own), its vehicles,
## supply, income, FOBs, towns, buildings and each squad's nerve.
static func _side(w: World, t: int, c: Dictionary, own: Dictionary) -> String:
	var out := ""
	var ti: Dictionary = w.rules.team_summary(true)[t] if w.rules else {}
	out += " | %s %s own=%s veh=%d sup=%d inc=%d/min fobs=%d towns=%d" % [Defs.TEAM_NAMES[t], str(c), str(own), _vehicles_of(w, t), int(ti.get("supply", 0)), int(ti.get("inc", 0)),
		(ti.get("fobs", []) as Array).size(), (ti.get("towns", []) as Array).size()]
	var bl := {}
	for st in w.structures:
		if st.team == t and st.skind != StructureKind.DEPOT and st.skind != StructureKind.TOWN:
			var key: String = st.skind + ("" if st.built else "*")
			bl[key] = int(bl.get(key, 0)) + 1
	out += " bld=%s" % str(bl)
	# each squad's nerve (and the drill it's in)
	var mor := []
	for sq: Variant in w.squads.values():
		if sq.team == t and sq.has_alive_members():
			mor.append("%d%s" % [int(sq.morale), ("/" + sq.drill) if sq.drill != "" else ""])
	out += " mor=%s" % ",".join(mor)
	return out


## The village dogs and cats by state, and how many have men near.
static func _pets(w: World) -> String:
	var by_st := {}
	var near := 0
	for p: Variant in w.pets:
		by_st[p.st] = int(by_st.get(p.st, 0)) + 1
		if not w.soldiers_near(p.position, 25.0).is_empty():
			near += 1
	return "\n   pets=%d by state %s, %d with men within 25 m" % [w.pets.size(), str(by_st), near]


## (settings "debug") every drone, vehicle and man, line by line.
static func _units(w: World) -> String:
	var out := ""
	for d: Variant in w.drones:
		out += "\n   drone%d phase=%d pos=%s tgt=%s life=%.1f dead=%s" % [d.eid, d.phase, str(d.position.snapped(Vector3.ONE * 0.1)), str(d.target_pos.round()), d.life_t, str(d.dead)]
	for v in w.vehicles:
		if v.vkind != "truck":
			out += "\n   %s%d t%d pos=%s hp=%d track=%s tgt=%s path=%d/%d" % [v.vkind, v.eid, v.team, str(v.position.round()), int(v.hp), str(v.track_broken), v.target.display_name() if v.target and not v.target.gone else "-", v.path_i, v.path.size()]
	for s in w.soldiers:
		out += """
   %s %s t%d %s pos=%s post=%s cov=%s at=%s h=%.2f m=%d up=%s bl=%s task=%s goal=%s supp=%d ammo=%d hp=%d tgt=%s vis=%d""" % [s.utype, s.sname, s.team, Soldier.Life.keys()[s.life], str(s.position.snapped(Vector3.ONE * 0.1)), Soldier.Post.keys()[s.posture], Soldier.Cov.keys()[s.cover_type], str(s.at_cover), s.cover_h, s.cover_mat, str(s.peek_up), str(s.blind), s.task, s.goal_kind, int(s.suppression), s.total_ammo(), int(s.hp), s.target.display_name() if s.target and not s.target.gone else "-", s.vis_targets.size()]
	return out


## (settings "debug_trucks") the supply lorries, the FOBs' and the towns' runs.
static func _supply_runs(w: World) -> String:
	var out := ""
	for v in w.vehicles:
		if v.vkind == "truck":
			out += "\n   truck%d t%d pos=%s route %d/%d ret=%s blocked=%.1f speed=%.1f" % [v.eid, v.team, str(v.position.round()), v.route_i, v.route.size(), str(v.returning), v.blocked_t, v.speed]
	for st in w.structures:
		if st.skind == StructureKind.FOB:
			out += "\n   fob %s t%d truck=%s truck_t=%.1f status=%s road=%d" % [st.sname, st.team, str(st.truck != null), st.truck_t, st.supply_status, st.road.size()]
	for tn: Variant in w.rules.town_list:
		out += "\n   town %s t%d stock=%d intact=%.2f cap=%d/%d truck=%s status=%s road=%d" % [tn.sname, tn.team, int(tn.supply), tn.intact, int(tn.cap_prog), tn.cap_team, str(tn.truck != null), tn.supply_status, tn.road.size()]
	return out


static func _vehicles_of(w: World, t: int) -> int:
	var n := 0
	for v in w.vehicles:
		if v.team == t and v.vkind != "truck":
			n += 1
	return n
