class_name PlayerOrders
extends RefCounted
## The orders a right click (or a click with an order armed) gives the
## selection: move, attack, garrison, board, build, demolish, a fire
## mission or an ability, worked out from what's under the cursor and
## sent as commands. PlayerInput keeps order_at and battery_lay
## as one-line calls.


## A fire_mission command's laying: its target, sheaf, rounds and, for a
## line, where the line ends.
static func fm_command(pi: PlayerInput, gp: Vector3, to: Vector3) -> Dictionary:
	var cmd := {"t": "fire_mission", "pos": gp, "rounds": pi.fm_rounds_now()}
	if to != Vector3.INF:
		cmd["sheaf"] = FireMission.LINE
		cmd["to"] = to
	else:
		cmd["sheaf"] = pi.fm_sheaf_now()
	return cmd


## A battery's laying for a support call (empty for anything else).
static func battery_lay(pi: PlayerInput) -> Dictionary:
	if not FireMission.BATTERIES.has(pi.ability.get_slice(":", 1)):
		return {}
	var to := pi.fm_line_end()
	if to != Vector3.INF:
		return {"sheaf": FireMission.LINE, "to": to}
	return {"sheaf": pi.fm_sheaf_now()}


static func order(pi: PlayerInput, screen: Vector2, shift: bool, face_in := Vector3.ZERO, kind := "") -> void:
	if not pi.can_command():
		return
	var gp := pi.world.cam.ground_point(screen)
	if pi.sel_unit != 0:
		unit_order(pi, screen, gp, shift, face_in)
		return
	if not pi.has_units():
		var st := pi.world.entity(pi.sel_structure) as Structure
		if st and st.team == pi.world.local_team and Defs.BUILDINGS.get(st.skind, {}).has("produces"):
			pi.world.send_cmd({"t": "rally", "building": pi.sel_structure, "pos": gp})
			pi._marker(gp, Color(0.4, 1.0, 0.4))
		return
	if kind.begins_with("intent:"):
		# command by intent: the XO places them and carries it out (see Delegation)
		pi.world.send_cmd({"t": "delegate", "intent": kind.trim_prefix("intent:"), "squads": pi.sel_squads, "vehicles": pi.sel_vehicles, "pos": gp, "face": face_in})
		pi._marker(gp, UiKit.ACCENT)
		Sfx.ui("click")
		return
	if kind == "rope":
		# transport helicopters hover over the spot and their men go down the ropes
		pi.world.send_cmd({"t": "rope", "vehicles": pi.sel_vehicles, "pos": gp})
		pi._marker(gp, Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	var tgt := pi.pick(screen)
	# (GDScript doesn't narrow a type on `is`: name each kind the target can be)
	var tst := tgt as Structure
	var tv := tgt as Vehicle
	var lt := pi.world.local_team
	if tst and tst.skind == StructureKind.TOWN and tst.team != lt:
		# a town that isn't ours: go and take it - fight in if the enemy holds
		# it, then hold its ground until the flag is ours
		pi.world.send_cmd({"t": "assault" if tst.team >= 0 else "defend", "squads": pi.sel_squads, "vehicles": pi.sel_vehicles, "pos": tst.zone_c})
		pi._marker(tst.zone_c, Color(1.0, 0.85, 0.3))
		Sfx.ui("click")
		return
	if tgt and tgt.is_hostile_to(lt) and tgt.seen_by_local():
		var ok := true
		var ts := tgt as Soldier
		if ts and ts.life != Soldier.Life.ALIVE and ts.life != Soldier.Life.DOWNED:
			ok = false
		if tst and tst.skind in [StructureKind.MINES]:
			ok = false
		if ok:
			pi.world.send_cmd({"t": "attack", "squads": pi.sel_squads, "vehicles": pi.sel_vehicles, "target": tgt.eid})
			pi._marker(tgt.position, Color(1.0, 0.3, 0.25))
			Sfx.ui("click")
			return
	if tst and tst.skind == StructureKind.BRIDGE and tst.needs_work() and not pi.sel_squads.is_empty():
		pi.world.send_cmd({"t": "work", "squads": pi.sel_squads, "target": tgt.eid})
		pi._marker(tgt.position, Color(1.0, 0.85, 0.3))
		Sfx.ui("click")
		return
	if Vantage.is_vantage(tgt) and not pi.sel_squads.is_empty() and not tgt.is_hostile_to(lt):
		# a tower to climb (whoever's it is): men up it
		pi.world.send_cmd({"t": "enter", "squads": pi.sel_squads, "target": tgt.eid})
		pi._marker(Vantage.foot(tst), Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	if tst and tst.team == lt and not pi.sel_squads.is_empty():
		# (a dug trench that's been knocked about is still a trench to get
		# into: a click on it is a move into it, not a call for shovels)
		if tst.needs_work() and not (tst.skind == StructureKind.TRENCH and tst.built):
			pi.world.send_cmd({"t": "work", "squads": pi.sel_squads, "target": tgt.eid})
			pi._marker(tgt.position, Color(1.0, 0.85, 0.3))
			Sfx.ui("click")
			return
		if tst.skind in [StructureKind.TUNNEL, StructureKind.MG_NEST, StructureKind.WATCHTOWER]:
			pi.world.send_cmd({"t": "enter", "squads": pi.sel_squads, "target": tgt.eid})
			pi._marker(tgt.position, Color(0.6, 0.9, 1.0))
			Sfx.ui("click")
			return
		# a dugout's doorway (anywhere else on a trench is a place to move to)
		if tst.skind == StructureKind.TRENCH and TrenchNet.has_dugout(tst) and Defs.flat(pi.world.cam.ground_point(screen) - TrenchNet.dugout_door(tst)).length() < 1.6:
			pi.world.send_cmd({"t": "enter", "squads": pi.sel_squads, "target": tst.eid})
			pi._marker(TrenchNet.dugout_door(tst), Color(0.6, 0.9, 1.0))
			Sfx.ui("click")
			return
	if tv and tv.team == lt and not pi.sel_vehicles.is_empty() and pi.sel_squads.is_empty():
		# a lift helicopter picks up one of our vehicles on its sling
		for id: Variant in pi.sel_vehicles:
			var hv := pi.world.entity(id) as Vehicle
			if hv and hv.base() == "lift_heli" and int(hv.vdef.get("sling", -1)) >= tv.weight() and not tv.is_heli() and not tv.is_boat() and tv != hv:
				pi.world.send_cmd({"t": "sling", "vehicles": [hv.eid], "target": tv.eid})
				# Show the order just outside the load, where the hull cannot hide it.
				var hull: Vector3 = tv._hull_size()
				pi._marker(tv.position, Color(0.6, 0.9, 1.0), maxf(0.8, 0.56 * maxf(hull.x, hull.z)))
				Sfx.ui("click")
				return
	if tv and tv.team == lt and not pi.sel_squads.is_empty() and tv.seats() > 0 and tv.health_frac() > 0.3 \
			and not (tv.is_heli() and tv.position.y - pi.world.ground_y(tv.position) > 1.0) and not has_engineers(pi):
		pi.world.send_cmd({"t": "board", "squads": pi.sel_squads, "target": tv.eid})
		pi._marker(tv.position, Color(0.6, 0.9, 1.0))
		Sfx.ui("click")
		return
	if tv and tv.team == lt and not pi.sel_squads.is_empty() and (tv.health_frac() < 0.99 or (tv.flags & Vehicle.F_TRACK) != 0):
		pi.world.send_cmd({"t": "work", "squads": pi.sel_squads, "target": tv.eid})
		pi._marker(tv.position, Color(1.0, 0.85, 0.3))
		return
	var c := Vector3.ZERO
	var n := 0
	for s: Variant in pi.selected_soldiers():
		c += s.position
		n += 1
	for id: Variant in pi.sel_vehicles:
		var v := pi.world.entity(id)
		if v:
			c += v.position
			n += 1
	var face := face_in
	if n > 0:
		c /= n
		if face.length() < 0.1:
			face = Defs.flat(gp - c).normalized()
	var t := kind if kind != "" else "move"
	# "faced": the facing was dragged out, so the vehicles end up that way too
	pi.world.send_cmd({"t": t, "squads": pi.sel_squads, "vehicles": pi.sel_vehicles, "pos": gp, "face": face, "mode": 1 if shift else 0,
		"faced": face_in.length() > 0.1})
	pi._marker(gp, {"assault": Color(1.0, 0.55, 0.3), "defend": Color(0.45, 0.75, 1.0)}.get(t, Color(0.5, 1.0, 0.5)))
	Sfx.ui("click")


## Orders for one hand-picked soldier: move (into the best cover there), attack,
## man a weapon, or (with abilities) throw.
static func unit_order(pi: PlayerInput, screen: Vector2, gp: Vector3, shift: bool, face: Vector3) -> void:
	var tgt := pi.pick(screen)
	var lt := pi.world.local_team
	if tgt and tgt.is_hostile_to(lt) and tgt.seen_by_local():
		pi.world.send_cmd({"t": "unit", "soldier": pi.sel_unit, "o": "attack", "target": tgt.eid})
		pi._marker(tgt.position, Color(1.0, 0.3, 0.25))
	elif tgt is Structure and ((tgt.team == lt and (tgt as Structure).is_mount()) or Vantage.is_vantage(tgt)):
		pi.world.send_cmd({"t": "unit", "soldier": pi.sel_unit, "o": "man", "target": tgt.eid})
		pi._marker(tgt.position, Color(0.6, 0.9, 1.0))
	else:
		pi.world.send_cmd({"t": "unit", "soldier": pi.sel_unit, "o": "move", "pos": gp, "face": face, "mode": 1 if shift else 0})
		pi._marker(gp, Color(0.5, 1.0, 0.5))
	Sfx.ui("click")


static func order_at(pi: PlayerInput, gp: Vector3) -> void:
	if not pi.can_command() or not pi.has_units():
		return
	pi.world.send_cmd({"t": "move", "squads": pi.sel_squads, "vehicles": pi.sel_vehicles, "pos": gp, "face": Vector3.ZERO, "mode": 0})
	pi._marker(gp, Color(0.5, 1.0, 0.5))


## Engineers in the selection (they'd rather repair a damaged vehicle than ride in it).
static func has_engineers(pi: PlayerInput) -> bool:
	for s: Variant in pi.selected_soldiers():
		if s.udef.get("engineer", false):
			return true
	return false


static func use_ability(pi: PlayerInput) -> void:
	use_ability_at(pi, pi.world.cam.ground_point(pi._mouse()), Vector3.INF)


## `to`: a fire mission dragged out into a line ends there (INF: clicked).
static func use_ability_at(pi: PlayerInput, gp: Vector3, to: Vector3) -> void:
	if pi.ability == "blow_bridge" or pi.ability == "rig_bridge":
		var br := pi.bridge_at(gp)
		if br == null or (pi.ability == "rig_bridge" and br.armed_for(pi.world.local_team)):
			Sfx.ui("error")
			return  # (still choosing: a click off any bridge doesn't spend the order)
		if br.armed_for(pi.world.local_team):
			# (rigged already: the word to fire it)
			pi.world.send_cmd({"t": "detonate", "target": br.eid})
		else:
			pi.world.send_cmd({"t": "demolish", "squads": pi.sel_squads, "target": br.eid, "hold": pi.ability == "rig_bridge"})
		pi._marker(br.position, Color(1.0, 0.45, 0.2))
		Sfx.ui("click")
		pi.ability = ""
		return
	if pi.ability == "drop":
		# to the barracks, and from there his soldier over that spot (or straight
		# back into the one he has on the field), as the key does
		pi._marker(gp, Color(0.85, 0.85, 0.85))
		Sfx.ui("click")
		pi.ability = ""
		if pi.world.hud:
			pi.world.hud.open_barracks(gp)
		else:
			pi.world.send_cmd({"t": "drop", "pos": gp})
		return
	var round_kind := pi.ability.get_slice("_", 1)  # he, smoke or illum
	var fm := fm_command(pi, gp, to)
	match pi.ability:
		"mortar_he", "mortar_smoke", "mortar_illum":
			fm.merge({"squads": pi.sel_squads, "kind": round_kind})
			pi.world.send_cmd(fm)
		"pit_he", "pit_smoke", "pit_illum":
			fm.merge({"building": pi.sel_structure, "kind": round_kind})
			pi.world.send_cmd(fm)
		"arty_he":
			fm.merge({"vehicles": pi.sel_vehicles, "kind": "he"})
			pi.world.send_cmd(fm)
		"support":
			pass
		_:
			if pi.sel_unit != 0:
				pi.world.send_cmd({"t": "unit", "soldier": pi.sel_unit, "o": "throw", "pos": gp, "kind": pi.ability})
			else:
				pi.world.send_cmd({"t": "throw", "squads": pi.sel_squads, "pos": gp, "kind": pi.ability})
	pi._marker(gp, Color(0.85, 0.85, 0.85) if round_kind in ["smoke", "illum"] else Color(1.0, 0.6, 0.2))
	Sfx.ui("click")
	pi.ability = ""
