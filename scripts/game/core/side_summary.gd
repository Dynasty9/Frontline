class_name SideSummary
extends RefCounted
## What each side's players are sent for their maps once a second: supply,
## FOBs, towns, every squad's orders, and the enemies the side knows of
## (its squads' reports and what its eyes have seen). Rules keeps
## team_summary and sides_read as one-line calls.


## Each side's summary for its players' maps, or {} for a side whose summary
## nobody gets (`everyone`: both, whoever is looking).
static func of(ru: Rules, everyone := false) -> Array:
	var out := []
	var read := 3 if everyone else sides_read(ru)
	var in_field := ru.used_by_side() if read != 0 else PackedInt32Array()
	for t in 2:
		if (read >> t) & 1 == 0:
			sightings(ru, t, {}, false)
			out.append({})
			continue
		var fl := []
		var sup := 0
		for f: Variant in ru.fobs(t):
			var status: String = "Wrecked" if f.wrecked else f.supply_status
			fl.append([f.eid, f.sname, int(f.supply), status])
			sup += int(f.supply)
		# every squad's current orders, for the map graphics: sid -> [order, where, facing, order number]
		var sq := {}
		for s: Variant in ru.world.squads.values():
			if s.team != t or not s.has_alive_members():
				continue
			var pl: Variant = null
			if s.plan != null:
				var role := "assault"
				for e: Variant in s.plan.support:
					if e.sq == s and int(e.team) < 0:
						role = "support"
				pl = s.plan.info() + [role]
			var shown: String = s.shown_order if s.shown_order != "" else ("defend" if not s.then_defend.is_empty() and s.order == SquadOrder.MOVE else ("bound" if s.technique == "bound" else s.order))
			sq[s.sid] = [shown, s.order_pos, s.facing, s.order_n, pl, int(s.morale) if s.morale >= 0.0 else -1, s.drill, s.vet, roundi(Veterancy.progress(s.vet_xp) * 100.0)]
		# intelligence: every enemy the team knows about, freshest report each
		var telling: Array[Squad] = []
		for s: Squad in ru.world.squads.values():
			if s.team == t and not s.known.is_empty():
				telling.append(s)
		var intel := reported(telling, ru.world.time)
		# and everything the side's eyes have seen - its towers, drones and
		# recon flights as much as its men - where it was last seen
		sightings(ru, t, intel, true)
		var il := intel.values()
		if il.size() > 80:
			il.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
			il = il.slice(0, 80)
		# the towns held: [eid, name, in the dump, status, supply a minute, the FOB its trucks run to]
		var tl := []
		for tn: Variant in ru.town_list:
			if tn.team == t:
				var to: String = tn.supply_parent.sname if tn.supply_parent and not tn.supply_parent.gone else ""
				tl.append([tn.eid, tn.sname, int(tn.supply), tn.supply_status, int(round(tn.town_rate())), to])
		out.append({"supply": sup, "units": in_field[t], "cap": ru.cap(t), "fobs": fl, "up": ru.upgrades[t].keys(), "sup": (ru.support_ready[t] as Dictionary).duplicate(), "sq": sq, "intel": il,
			"marks": (ru.marks[t] as Array).duplicate(), "towns": tl, "inc": ru.income(t),
			"dg": ru.world.delegation.summary(t) if ru.world.delegation else [], "nk": ru.nuke.summary()})
	return out


## The sides whose summary somebody gets, a bit each: those the players are on,
## both for an observer or a recording, and both on a host with a window of its
## own (its map can show either). In a solo battle, simulated in a process of
## its own, that leaves out the AI's side, whose summary was never sent.
static func sides_read(ru: Rules) -> int:
	if ru.world.has_view or ru.world.recording:
		return 3
	var read := 1 << ru.world.local_team if ru.world.local_team >= 0 else 0
	for p: int in ru.world.ready_peers:
		var view := ru.world.replication.view_of(p)
		if view < 0:
			return 3
		read |= 1 << view
	return read


## What side `t`'s eyes have seen: whoever has fallen, gone or not been seen for
## 90 s is forgotten (whether or not anyone is shown the rest: the battle asks
## `sighted` too), and when it's `shown` the others are added to `intel`, where
## no squad has a fresher report.
static func sightings(ru: Rules, t: int, intel: Dictionary, shown: bool) -> void:
	var sg: Dictionary = ru.sighted[t]
	for id: Variant in sg.keys():
		var it: Array = sg[id]
		var age: float = ru.world.time - float(it[2])
		if age > 90.0 or not is_instance_valid(it[0]):
			sg.erase(id)
			continue
		var e: Entity = it[0]
		var man := e as Soldier
		if e.gone or (man != null and man.life != Soldier.Life.ALIVE):
			sg.erase(id)
			continue
		if not shown or age < 2.0 or (intel.has(id) and float(intel[id][2]) <= age):
			continue  # in sight right now (drawn as itself), or a squad has a fresher report
		var v := e as Vehicle
		intel[id] = [it[1], String(MapSymbols.vehicle_symbol(v.vkind)[0]) if v != null else "inf", age]


## Every enemy these squads of one side have had word of in the last 90 s, as
## the map shows them: eid -> [where, what kind, how long ago], the freshest
## report of each. (The squads know most of the same enemies: the freshest
## reports are found first, natively, from the squads' flat copies of what they
## know, and only those few are looked at. A man's or a vehicle's reports all
## name the same one, so whether he still counts is the same for each.)
static func reported(squads: Array[Squad], now: float) -> Dictionary:
	var ids: Array[PackedInt64Array] = []
	var times: Array[PackedFloat64Array] = []
	for s in squads:
		if s._tp_stale:
			s._copy_contacts()
		ids.append(s._tp_id)
		times.append(s._tp_t)
	var intel := {}
	var fresh := SideIntel.freshest(ids, times, now, 90.0)
	for q in range(0, fresh.size(), 2):
		var by := squads[fresh[q]]
		var i := fresh[q + 1]
		if not is_instance_valid(by._tp_e[i]):
			continue
		var e := by._tp_e[i]
		var man := e as Soldier
		if e.gone or (man != null and man.life != Soldier.Life.ALIVE):
			continue
		var kind := "inf"
		if man == null:
			var v := e as Vehicle
			if v != null:
				kind = String(MapSymbols.vehicle_symbol(v.vkind)[0])
			elif e is Structure:
				kind = "post"
		intel[by._tp_id[i]] = [by._tp_pos[i], kind, now - by._tp_t[i]]
	return intel
