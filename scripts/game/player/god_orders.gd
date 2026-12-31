class_name GodOrders
extends RefCounted
## God mode's orders and the console's cheats, as the host carries them out
## (GodMode is the editor that sends them, on the player's own machine). The
## host takes them from any player (allowed), never from an AI commander or in
## a replay; in multiplayer everyone is told when one is used (_announce).


## Whether the host takes god mode's orders from this peer: any player, in a
## solo battle or in multiplayer; never an AI commander, and never in a replay.
static func allowed(w: World, peer: int) -> bool:
	return peer > 0 and not w.settings.get("replay", false)


## In a battle with others in it, everyone hears what a player did with god
## mode or the console's cheats (nobody is surprised by a battle ending, or a
## FOB's stock leaping). A solo battle's private simulation has nobody else.
static func _announce(w: World, peer: int, text: String) -> void:
	if LocalServer.child or Net.players.size() < 2:
		return
	var who := String(Net.players[peer].get("name", "A player")) if Net.players.has(peer) else "A player"
	w.send_msg(-1, "system", "%s %s." % [who, text])


## God mode's orders and the console's cheats (see allowed).
const ORDERS := ["god", "god_place", "god_line", "god_remove", "god_end", "god_supply", "god_research", "god_weather", "god_vet", "god_fog"]
## The most supply one order hands out, and what it hands out if not told.
const SUPPLY_MOST := 100000
const SUPPLY_DEFAULT := 1000


## (host) One of god mode's orders (the console's god, win, lose and supply):
## "god" (on / off: the fog of war lifted for this player), "god_place" (what,
## key, pos, yaw; side, for a building), "god_line" (key, side, items: a line
## of walls, wire or trench, [[pos, yaw, length], ...]), "god_remove" (ids), "god_end" (win:
## the battle won or lost there and then), "god_supply" (amount, to the
## player's own FOBs), "god_research" (key, or "all"; side, or the player's),
## "god_weather" (mood: the battle's time of day and weather, for everyone)
## or "god_fog" (off: the fog of war lifted for this player, or back).
static func execute(w: World, peer: int, d: Dictionary) -> void:
	if not allowed(w, peer):
		if peer > 0:
			w.send_msg_to(peer, "alert", "God mode can't change a replay.")
		return
	match String(d.get("t", "")):
		"god":
			if bool(d.get("on", false)):
				if not w.god_peers.has(peer):
					_announce(w, peer, "turned god mode on")
				w.god_peers[peer] = true
			else:
				w.god_peers.erase(peer)
			w.stat("god_on" if bool(d.get("on", false)) else "god_off")
		"god_place":
			if place(w, peer, String(d.get("what", "")), String(d.get("key", "")), d.get("pos", Vector3.INF), float(d.get("yaw", 0.0)), int(d.get("side", -1))) != null:
				w.stat("god_placed")
		"god_line":
			for i in line(w, peer, String(d.get("key", "")), d.get("items", []), int(d.get("side", -1))):
				w.stat("god_placed")
		"god_remove":
			var ids: Array = d.get("ids", [])
			for i in mini(ids.size(), GodMode.REMOVE_MOST):
				if remove(w, w.entities.get(int(ids[i]))):
					w.stat("god_removed")
		"god_end":
			end_battle(w, peer, bool(d.get("win", true)))
		"god_supply":
			give_supply(w, peer, int(d.get("amount", SUPPLY_DEFAULT)), int(d.get("side", -1)))
		"god_research":
			research(w, peer, String(d.get("key", "all")), int(d.get("side", -1)))
		"god_weather":
			weather(w, peer, String(d.get("mood", "")))
		"god_vet":
			set_vet(w, peer, int(d.get("rank", 0)), int(d.get("side", -1)))
		"god_fog":
			set_fog(w, peer, bool(d.get("off", false)))
	# A held battle sends nothing until it runs on (World._simulate flushes
	# each tick): send what changed now, so the editor sees it at once.
	if Engine.time_scale <= 0.0:
		w.replication.flush()
		w.replication.reveal_pass()


## (host) Turns the battle's time of day and weather to `m` for every player
## (World.set_mood): the night's short sight and the rain's damp fires with it.
static func weather(w: World, peer: int, m: String) -> bool:
	if not Atmosphere.MOODS.has(m):
		_refuse(w, peer, "No such weather.")
		return false
	if not w.set_mood(m):
		return false
	_announce(w, peer, "turned the weather to %s" % SettingsPanel.weather_name(m).to_lower())
	w.stat("god_weather")
	return true


## (host) Lifts the fog of war for one player, or brings it back. Only what he's
## sent changes: what the men on either side see, and shoot at, stays as it was.
static func set_fog(w: World, peer: int, off: bool) -> void:
	if off == w.fogless_peers.has(peer):
		return
	if off:
		w.fogless_peers[peer] = true
		_announce(w, peer, "turned the fog of war off for themselves")
	else:
		w.fogless_peers.erase(peer)
	w.stat("fog_off" if off else "fog_on")


## (host) Puts a soldier, a squad or a vehicle down at `pos` facing `heading`.
## Units of the player's own side are his to command; the other side's go to
## its AI commander. Returns the squad or vehicle (null if it can't go there).
static func place(w: World, peer: int, what: String, k: String, pos: Variant, heading: float, asked := -1) -> Variant:
	if not pos is Vector3 or not what in GodMode.CATS:
		return null
	var p: Vector3 = pos
	if absf(p.x) > MapDims.HALF - GodMode.EDGE or absf(p.z) > MapDims.HALF - GodMode.EDGE:
		_refuse(w, peer, "Too close to the map's edge.")
		return null
	var side := GodMode.side_of(what, k, asked)
	if side < 0 or side > 1 or GodMode.catalog(side, what).find(k) < 0:
		return null
	var owner_id := peer if w.team_of_peer(peer) == side else -1 - side
	var face := Vector3(-sin(heading), 0.0, -cos(heading))
	match what:
		"vehicle":
			var vd: Dictionary = Defs.VEHICLES[k]
			var at: Vector3
			if String(vd.get("base", "")) == "boat":
				at = w.nav.nearest_boat(p, 40.0)
				if at == Vector3.INF:
					_refuse(w, peer, "A boat goes on open water.")
					return null
			else:
				at = w.nav.nearest_walkable(p, true)
			var v: Vehicle = w.spawn("vehicle", {"vkind": k, "team": side, "owner": owner_id, "pos": at, "yaw": heading})
			# (a vehicle comes with its section aboard, as one from the factory does)
			if not vd.get("supply", false) and String(vd.get("carry", "")) != "":
				v.embark_new_squad()
			if not vd.get("air", false):
				v.order_stop()
			return v
		"squad":
			var def: Dictionary = Defs.SQUADS[k]
			var sq: Squad = w.new_squad(side, owner_id, k)
			_men(w, sq, def.members, p, heading, face)
			return sq
		"building":
			return _build(w, peer, side, owner_id, k, p, heading)
		"soldier":
			# a man on his own still needs a squad to think with: one of his own
			var sq: Squad = w.new_squad(side, owner_id, "rifle_squad" if side == 0 else "fighter_cell")
			_men(w, sq, [k], p, heading, face)
			return sq
	return null


## (host) A line of walls, wire, sandbags or trench, each piece put down
## finished where it can go (as a drag in the build menu lays them). How many
## went down.
static func line(w: World, peer: int, k: String, items: Variant, asked := -1) -> int:
	var side := GodMode.side_of("building", k, asked)
	if not items is Array or side < 0 or side > 1 or GodMode.catalog(side, "building").find(k) < 0:
		return 0
	var owner_id := peer if w.team_of_peer(peer) == side else -1 - side
	var laid := 0
	var why := ""
	var its: Array = items
	for i in mini(its.size(), GodMode.LINE_MOST):
		var it: Variant = its[i]
		if not it is Array or (it as Array).size() < 2 or not it[0] is Vector3:
			continue
		var p: Vector3 = it[0]
		if absf(p.x) > MapDims.HALF - GodMode.EDGE or absf(p.z) > MapDims.HALF - GodMode.EDGE:
			continue
		# (a trench's pieces are cut to the line's zigzag, as World's build_many does)
		var sz := Vector3.ZERO
		if k == "trench" and (it as Array).size() > 2:
			sz = Vector3(clampf(float(it[2]), 1.5, 8.0), 3.0, (Defs.BUILDINGS[k].size as Vector2).y)
		var err := w.placement_error(side, k, p, float(it[1]), true)
		if err != "":
			why = err
			continue
		if _build(w, peer, side, owner_id, k, p, float(it[1]), sz) != null:
			laid += 1
	if laid == 0 and why != "":
		_refuse(w, peer, why)
	return laid


## (host) A building put down finished, as if its engineers had just packed up:
## no FOB in reach needed, nor supply, but the ground has to take it (not
## steep, not in the water, nothing already standing there).
static func _build(w: World, peer: int, side: int, owner_name: int, k: String, p: Vector3, heading: float, size := Vector3.ZERO) -> Structure:
	var err := w.placement_error(side, k, p, heading, true)
	if err != "":
		_refuse(w, peer, err)
		return null
	p.y = w.terrain.landform.height(p) if w.terrain != null else 0.0
	var props := {"skind": k, "team": side, "owner": owner_name, "pos": p, "yaw": heading, "built": false, "progress": 0.0}
	if size != Vector3.ZERO:
		props["size"] = size
	if k == "fob":
		props["sname"] = w.rules.next_fob_name(side)
	var st: Structure = w.spawn("structure", props)
	st._complete()
	return st


## Says why a click put nothing down, to the player who clicked.
static func _refuse(w: World, peer: int, why: String) -> void:
	if peer > 0:
		w.send_msg_to(peer, "alert", why)


## Lines the men up three abreast behind `p`, the rows turned to face the way
## they were put down (Rules.spawn_squad's formation, turned).
static func _men(w: World, sq: Squad, members: Array, p: Vector3, heading: float, face: Vector3) -> void:
	var right := Vector3(-face.z, 0.0, face.x)
	var i := 0
	for ut: Variant in members:
		var off := right * float(i % 3 - 1) * 1.4 - face * float(i / 3) * 1.4
		var at := w.nav.nearest_walkable(p + off)
		var s: Soldier = w.spawn("soldier", {"utype": ut, "team": sq.team, "owner": sq.owner, "pos": at, "yaw": heading,
			"squad": sq.sid, "name": w.rules.random_name(sq.team)})
		sq.add(s)
		i += 1
	sq.order_pos = p
	sq.facing = face


## (host) Ends the battle there and then, won or lost for the player's side. A
## mission ends as its own way does (accomplished or failed, the objectives as
## they stand); a battle goes to the side that "won" it.
static func end_battle(w: World, peer: int, win: bool) -> bool:
	if w.winner >= 0:
		return false
	var side := w.team_of_peer(peer)
	if w.mission:
		_announce(w, peer, "ended the mission from the console")
		w.mission._finish(win, "Ended from the console.")
	elif side >= 0:
		_announce(w, peer, "ended the battle from the console")
		w.declare_winner(side if win else 1 - side)
	else:
		# (an observer has no side to win or lose for)
		w.send_msg_to(peer, "alert", "You're watching: there's no side of yours to win or lose.")
		return false
	w.stat("god_won" if win else "god_lost")
	return true


## (host) Supply for the player's side, shared out among its FOBs that stand
## (as if lorries had brought it). False if it has none to put it in.
static func give_supply(w: World, peer: int, amount: int, asked := -1) -> bool:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	var fobs: Array = w.rules.fobs(side, false) if side >= 0 else []
	if fobs.is_empty():
		w.send_msg_to(peer, "alert", "No FOB of yours to put supply in." if side >= 0 else "You're watching: there's no side of yours to supply.")
		return false
	amount = clampi(amount, 1, SUPPLY_MOST)
	var each := amount / fobs.size()
	for i in fobs.size():
		var f: Structure = fobs[i]
		f.supply += float(each + (amount - each * fobs.size() if i == 0 else 0))
		f.net_dirty = true
	w.stat("god_supply")
	_announce(w, peer, "gave %s %d supply from the console" % [Defs.TEAM_NAMES[side], amount])
	w.send_msg_to(peer, "info", "%d supply delivered to %s FOBs." % [amount, "your" if side == w.team_of_peer(peer) else Defs.TEAM_NAMES[side] + "'"])
	return true


## (host) Every squad of the player's side (or the side asked) made this
## veterancy rank, 0 green to Veterancy.TOP; -1 gives each one a different
## rank (to see them side by side). Returns how many squads changed.
static func set_vet(w: World, peer: int, rank: int, asked := -1) -> int:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	if side < 0:
		w.send_msg_to(peer, "alert", "You're watching: there's no side of yours.")
		return 0
	var n := 0
	for q: Squad in w.squads.values():
		if q.team != side or not q.has_alive_members():
			continue
		var r := clampi(rank if rank >= 0 else n % (Veterancy.TOP + 1), 0, Veterancy.TOP)
		q.vet_xp = Veterancy.XP_AT[r]
		q.vet = r
		n += 1
	w.stat("god_vet")
	_announce(w, peer, "set %s squads' veterancy from the console" % Defs.TEAM_NAMES[side])
	return n


## (host) Research done at once for a side (the player's, unless asked): one
## step and every step it needs first, or "all" of its side's tree. Returns
## how many steps it took (0: nothing new, or nothing by that name).
static func research(w: World, peer: int, k_key: String, asked := -1) -> int:
	var side := asked if asked == 0 or asked == 1 else w.team_of_peer(peer)
	if side < 0:
		_refuse(w, peer, "You're watching: say which side's research (coalition or rebels).")
		return 0
	var want := []
	if k_key == "all":
		for k: Variant in Defs.UPGRADES:
			if side in Defs.UPGRADES[k].teams:
				want.append(k)
	elif Defs.UPGRADES.has(k_key) and side in Defs.UPGRADES[k_key].teams:
		want.append(k_key)
	else:
		_refuse(w, peer, "No research \"%s\" for the %s." % [k_key, Defs.TEAM_NAMES[side]])
		return 0
	# and every step those need first
	var i := 0
	while i < want.size():
		for r: Variant in Defs.requires_of(String(want[i])):
			if not want.has(r) and Defs.UPGRADES.has(r) and side in Defs.UPGRADES[r].teams:
				want.append(r)
		i += 1
	# each done once what it needs is (the tree is shallow: a few passes settle it)
	var done := 0
	var moved := true
	while moved:
		moved = false
		for k: Variant in want:
			if w.rules.has_upgrade(side, String(k)):
				continue
			var is_ready := true
			for r: Variant in Defs.requires_of(String(k)):
				if not w.rules.has_upgrade(side, String(r)):
					is_ready = false
			if is_ready:
				w.rules.apply_upgrade(side, String(k))
				done += 1
				moved = true
	if done > 0:
		w.stat("god_research")
		_announce(w, peer, "gave the %s %s from the console" % [Defs.TEAM_NAMES[side], "all their research" if k_key == "all" else String(Defs.UPGRADES[k_key].name)])
	elif peer > 0:
		w.send_msg_to(peer, "info", "The %s have that already." % Defs.TEAM_NAMES[side])
	return done


## (host) Takes a soldier or a vehicle off the field, and whoever rides in the
## vehicle with it. A vehicle a player is driving, or a player's own body,
## stays. True if it went.
static func remove(w: World, e: Variant) -> bool:
	if not is_instance_valid(e) or not (e is Soldier or e is Vehicle) or e.gone:
		return false
	if e is Vehicle:
		var v: Vehicle = e
		if v.piloted:
			return false
		for m: Variant in v.passengers.duplicate():
			if is_instance_valid(m) and not m.gone:
				w.despawn(m)
		v.passengers.clear()
	elif e is Soldier and (e.ctl_peer > 0 or e.utype in GodMode.SKIP_UNITS):
		return false
	w.despawn(e)
	return true
