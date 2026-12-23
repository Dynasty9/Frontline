class_name StructureProduction
extends RefCounted
## What a building that trains men, builds vehicles or researches does with
## its queue: taking an order (paid for from a nearby FOB, checked against the
## doctrine and the unit cap), cancelling the last one, and turning the first
## into a squad, a vehicle or an upgrade when its time is up. The queue stays
## on the Structure (it's replicated with it); these are static functions of it.


static func queue_item(st: Structure, peer: int, item: String) -> void:
	if not st.built or st.skind == StructureKind.RESEARCH:
		return
	var prods: Array = Defs.BUILDINGS[st.skind].produces[st.team]
	if not item in prods or st.queue.size() >= 6:
		return
	var def: Dictionary = Defs.SQUADS[item] if Defs.SQUADS.has(item) else Defs.VEHICLES[item]
	var need := st.world.rules.tier_needed(st.team, item)
	if need != "":
		st.world.rules.notify(peer, st.team, "%s needs research first: %s." % [def.name, need])
		return
	if not st.world.rules.spend(st.team, st.position, def.cost):
		st.world.rules.notify(peer, st.team, "Not enough supply at a nearby FOB for %s (%d)." % [def.name, def.cost])
		return
	st.world.battle.spent(peer, st.team, def.cost)
	st.queue.append({"item": item, "t": float(def.time), "total": float(def.time), "owner": peer, "cost": def.cost})
	StructureProduction.queue_changed(st)


static func queue_research(st: Structure, peer: int, item: String) -> void:
	if not st.built or st.skind != StructureKind.RESEARCH or not Defs.UPGRADES.has(item):
		return
	var def: Dictionary = Defs.UPGRADES[item]
	if not st.team in def.teams or st.world.rules.has_upgrade(st.team, item) or st.queue.size() >= 4:
		return
	for rq: Variant in Defs.requires_of(item):
		if not st.world.rules.has_upgrade(st.team, String(rq)):
			st.world.rules.notify(peer, st.team, "%s needs %s first." % [def.name, Defs.item_name(String(rq))])
			return
	for q: Variant in st.queue:
		if q.item == item:
			return
	if not st.world.rules.spend(st.team, st.position, def.cost):
		st.world.rules.notify(peer, st.team, "Not enough supply for %s (%d)." % [def.name, def.cost])
		return
	st.world.battle.spent(peer, st.team, def.cost)
	st.queue.append({"item": item, "t": float(def.time), "total": float(def.time), "owner": peer, "cost": def.cost})
	StructureProduction.queue_changed(st)


static func cancel_last(st: Structure, _peer: int) -> void:
	if st.queue.is_empty():
		return
	var q: Dictionary = st.queue.pop_back()
	st.world.rules.refund(st.team, st.position, int(q.cost))
	st.world.battle.spent(int(q.owner), st.team, -int(q.cost))
	StructureProduction.queue_changed(st)


static func queue_changed(st: Structure) -> void:
	st.queue_items = []
	for q: Variant in st.queue:
		st.queue_items.append(q.item)
	st.net_dirty = true
	st.world.push_props(st, {"queue": st.queue_items})


static func tick(st: Structure, dt: float) -> void:
	if st.queue.is_empty():
		if st.queue_frac != 0.0:
			st.queue_frac = 0.0
			st.net_dirty = true
		return
	var q: Dictionary = st.queue[0]
	if st.skind != StructureKind.RESEARCH:
		var capn := 0
		if Defs.SQUADS.has(q.item):
			capn = (Defs.SQUADS[q.item].members as Array).size()
		else:
			capn = int(Defs.VEHICLES[q.item].cap)
		if not st.world.rules.has_cap(st.team, capn):
			if st.prod_status != "cap":
				st.prod_status = "cap"
				st.world.rules.notify(int(q.owner), st.team, "Unit cap reached. Build another FOB to raise it.")
			return
	st.prod_status = ""
	q.t -= dt
	var f: float = 1.0 - q.t / q.total
	if absf(f - st.queue_frac) > 0.02:
		st.queue_frac = f
		st.net_dirty = true
	if q.t > 0.0:
		return
	st.queue.pop_front()
	StructureProduction.queue_changed(st)
	# (ordered by someone who has since left: whoever took over their forces
	# gets it, and it goes back to them if they rejoin)
	var by := int(q.owner)
	var owner_id := st.world.players.acting_owner(by, st.team)
	st.world.battle.fielded(owner_id, st.team, String(q.item))
	if st.skind == StructureKind.RESEARCH:
		st.world.rules.apply_upgrade(st.team, String(q.item))
		return
	var dest := st.rally if st.rally != Vector3.INF else st.exit_pos() + st.front_dir() * 8.0
	if Defs.SQUADS.has(q.item):
		st.world.players.hold_for(by, st.world.rules.spawn_squad(String(q.item), st.team, owner_id, st.exit_pos(), dest))
	else:
		var heli: bool = Defs.VEHICLES.has(q.item) and Defs.VEHICLES[q.item].get("air", false)
		var spawn_at: Vector3 = st.position if heli else st.world.nav.nearest_walkable(st.exit_pos() + st.front_dir() * 2.0, true)
		if String(Defs.VEHICLES.get(q.item, {}).get("base", "")) == "boat":
			# off the end of the jetty
			spawn_at = st.world.nav.nearest_boat(st.position + st.front_dir() * (st.size.z * 0.5 + 16.0), 50.0)
			if spawn_at == Vector3.INF:
				spawn_at = st.position + st.front_dir() * (st.size.z * 0.5 + 16.0)
			dest = st.rally if st.rally != Vector3.INF else spawn_at + st.front_dir() * 14.0
		var v := st.world.spawn("vehicle", {"vkind": q.item, "team": st.team, "owner": owner_id, "pos": spawn_at, "yaw": st.yaw})
		if heli:
			v.heli_home = st
			if not v.vdef.get("supply", false):
				v.embark_new_squad()  # a troop helicopter comes with its section aboard
			if v.base() == "uav":
				v.order_move(dest)
		else:
			v.embark_new_squad()
			v.order_move(dest)
		st.world.players.hold_for(by, v)
	st.world.send_msg(st.team, "info", "%s ready." % Defs.item_name(String(q.item)), null)
