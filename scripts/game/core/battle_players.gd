class_name BattlePlayers
extends RefCounted
## (server) The players coming into a battle, leaving it and coming back: who
## takes over a side's forces when its commander goes, what is held for him
## while he's away, and handing it back when he returns. The lobby's signals
## (Net.player_joined/left/rejoined) arrive here through on_*, which log them
## for a replay; a replay gives them again through joined/left/rejoined.

var world: World
## (server) What each player who has left commanded, by the peer id they had:
## {"squads": {sid: true}, "vehicles": {eid: true}}. Teammates or the AI
## command it meanwhile; it goes back to them if they rejoin.
var away_forces := {}


func _init(w: World) -> void:
	world = w


func on_joined(id: int, team: int, pname: String) -> void:
	var reclaim := LocalServer.disconnected_peer if world.child_rules else 0
	world.log_input(id, {"t": "@joined", "team": team, "name": pname, "reclaim": reclaim, "player": Net.players.get(id, {})})
	if world.child_rules:
		LocalServer.disconnected_peer = 0
	joined(id, team, pname, reclaim)


## A player has come into the battle; `reclaim`, a local battle's player back
## under a new connection: what was his (peer `reclaim`) is his again.
func joined(id: int, team: int, pname: String, reclaim: int) -> void:
	if world.recording:
		world.recording.order(id, {"t": "player_joined", "team": team, "name": pname})

	if reclaim != 0:
		var old := reclaim
		for sq: Variant in world.squads.values():
			if sq.owner == old:
				sq.owner = id
		for e: Entity in world.entities.values():
			if e.owner_peer == old:
				e.owner_peer = id
				world.push_props(e, {"owner": id})
		if world.mission:
			world.mission.owner_changed(old, id)
		return
	world.battle.joined(id, team)
	if world.mission:
		if team == world.mission.side:
			world.mission.player_joined(id)
		world.send_msg(-1, "system", "%s joined the mission." % pname)
		return
	var f: Structure = null
	for st: Variant in world.rules.fobs(team, false):
		if f == null or st.completed_order < f.completed_order:
			f = st
	if f:
		var fwd := Vector3.FORWARD if team == 0 else Vector3.BACK
		var side := Vector3.RIGHT * _rng_side()
		world.rules.spawn_squad("rifle_squad" if team == 0 else "fighter_cell", team, id, f.position + fwd * 11.0 + side, f.position + fwd * 18.0 + side)
		world.rules.spawn_squad("engineer_team" if team == 0 else "digger_team", team, id, f.position - fwd * 10.0 + side)
	world.send_msg(-1, "system", "%s joined the battle on the %s side." % [pname, Defs.TEAM_NAMES[team]])


func _rng_side() -> float:
	return world.rng.randf_range(-12.0, 12.0)


## Who takes over a side's forces when one of its commanders goes: another
## player on that side, or else the AI.
func heir_of(team: int) -> int:
	var heir := 0
	for pid: Variant in Net.players:
		if int(Net.players[pid].team) == team:
			heir = int(pid)
	return heir if heir != 0 else -1 - team


## Who commands for `peer`: the peer, while they're here; while they're away,
## whoever took over their forces.
func acting_owner(peer: int, team: int) -> int:
	if peer <= 0 or Net.players.has(peer):
		return peer
	return heir_of(team)


## A squad or vehicle that came for a player who has left (one they had
## queued, say): it's theirs again if they come back.
func hold_for(peer: int, e: Variant) -> void:
	var keep: Dictionary = away_forces.get(peer, {})
	if keep.is_empty():
		return
	if e is Squad:
		keep.squads[(e as Squad).sid] = true
	elif e is Vehicle:
		keep.vehicles[(e as Vehicle).eid] = true
		for m: Variant in (e as Vehicle).passengers:
			if is_instance_valid(m) and m.squad:
				keep.squads[m.squad.sid] = true


func give_squad(sq: Squad, to: int) -> void:
	sq.owner = to
	for m in sq.members:
		m.owner_peer = to
		world.push_props(m, {"owner": to})


func give_vehicle(v: Vehicle, to: int) -> void:
	v.owner_peer = to
	world.push_props(v, {"owner": to})


func on_left(id: int, team: int, pname: String) -> void:
	world.log_input(id, {"t": "@left", "team": team, "name": pname})
	left(id, team, pname)


func left(id: int, team: int, pname: String) -> void:
	if world.recording:
		world.recording.order(id, {"t": "player_left", "team": team, "name": pname})
	world.forget_peer(id)
	if world.child_rules:
		return  # the authenticated launcher can reclaim exactly these forces
	if team < 0:
		world.send_msg(-1, "system", "%s left the game." % pname)
		return
	var new_owner := heir_of(team)
	var heir := maxi(new_owner, 0)  # (0: nobody left, the AI takes over)
	var keep := {"squads": {}, "vehicles": {}}
	for sq: Variant in world.squads.values():
		if sq.owner == id:
			keep.squads[sq.sid] = true
			give_squad(sq, new_owner)
	for v in world.vehicles:
		if v.owner_peer == id:
			keep.vehicles[v.eid] = true
			give_vehicle(v, new_owner)
	away_forces[id] = keep
	if world.mission:
		world.mission.owner_changed(id, new_owner)
		world.send_msg(-1, "system", "%s left the mission." % pname)
		return
	if heir == 0:
		var has_ai := false
		for c: Variant in world.commanders:
			if c.team == team:
				has_ai = true
		if not has_ai:
			world.commanders.append(CommanderAI.new(world, team))
		world.send_msg(-1, "system", "%s left. The AI takes over their forces." % pname)
	else:
		world.send_msg(-1, "system", "%s left. %s takes command of their forces." % [pname, String(Net.players[heir].name)])


## A player back after a dropped connection, a crash or a restart. Whatever of
## their force is still fighting comes back to them from whoever held it, and
## an AI that only stood in for a side left without commanders hands back
## command too (with all it was holding).
func on_rejoined(id: int, old_id: int, team: int, pname: String) -> void:
	if world.child_rules:
		on_joined(id, team, pname)
		return
	world.log_input(id, {"t": "@rejoined", "old": old_id, "team": team, "name": pname, "player": Net.players.get(id, {})})
	rejoined(id, old_id, team, pname)


func rejoined(id: int, old_id: int, team: int, pname: String) -> void:
	var keep: Dictionary = away_forces.get(old_id, {})
	away_forces.erase(old_id)
	world.battle.rejoined(old_id, id, team)
	world.stat("rejoined")
	if team < 0:
		world.send_msg(-1, "system", "%s is back, watching." % pname)
		return
	var back := 0
	for sid: Variant in keep.get("squads", {}):
		var sq: Squad = world.squads.get(int(sid))
		if sq and sq.team == team and sq.has_alive_members():
			give_squad(sq, id)
			back += 1
	for eid: Variant in keep.get("vehicles", {}):
		var v: Variant = world.entities.get(int(eid))
		if v is Vehicle and not v.gone and v.team == team:
			give_vehicle(v, id)
			back += 1
	for i in back:
		world.stat("rejoin_returned")
	# what they had queued is still on its way to them
	for st in world.structures:
		for q: Variant in st.queue:
			if int(q.owner) == old_id:
				q.owner = id
	if world.mission:
		world.mission.player_rejoined(id, back > 0)
		world.send_msg(-1, "system", "%s is back in the mission." % pname)
		return
	var ai := -1 - team
	var stood_down := false
	if not team in world.settings.get("ai_teams", []):
		for c: Variant in world.commanders.duplicate():
			if c.team == team:
				world.commanders.erase(c)
				stood_down = true
	if stood_down:
		for sq: Variant in world.squads.values():
			if sq.team == team and sq.owner == ai:
				give_squad(sq, id)
		for v in world.vehicles:
			if v.team == team and v.owner_peer == ai and not v.is_auto():
				give_vehicle(v, id)
		world.stat("rejoin_ai_stood_down")
		world.send_msg(-1, "system", "%s is back and takes command from the AI." % pname)
	elif back > 0:
		world.send_msg(-1, "system", "%s is back and takes command of their forces again." % pname)
	else:
		world.send_msg(-1, "system", "%s is back in the battle." % pname)
