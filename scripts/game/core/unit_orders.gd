class_name UnitOrders
extends RefCounted
## The host carrying out one order to a side's own units, a player's or an AI
## commander's (World.execute_cmd hands it everything but god mode's orders):
## who may give it, which of the named squads and vehicles take it, and what
## each kind of order ("t") has them do. One is made for each order.

var w: World
var peer: int
var team: int
## The kind of order ("move", "attack", "build"...): see run.
var t: String
var d: Dictionary
## The named squads and vehicles this peer may command (squads_of, vehicles_of).
var sqs: Array
var vehs: Array


## (host) Carry out an order from this peer (World.execute_cmd).
static func execute(world: World, from_peer: int, order: Dictionary) -> void:
	if String(order.get("t", "")) == "demo_support":
		if _demo_ok(world, from_peer):
			world.rules.demo_support(String(order.get("kind", "")), order.pos, order.get("dir", Vector3.ZERO), support_lay(order))
		return
	var side := world.team_of_peer(from_peer)
	if not side in [0, 1] or world.winner >= 0:
		return
	if world.mission:
		world.mission.on_cmd(from_peer, order)
	UnitOrders.new(world, from_peer, side, order).run()


func _init(world: World, from_peer: int, side: int, order: Dictionary) -> void:
	w = world
	peer = from_peer
	team = side
	d = order
	t = d.get("t", "")
	sqs = squads_of(w, peer, d.get("squads", []))
	vehs = vehicles_of(w, peer, d.get("vehicles", []))


## Who takes it, then what they do.
func run() -> void:
	# a routed squad runs whatever it's told, until it has rallied
	for sq: Variant in sqs.duplicate():
		if sq.drill == SquadDrill.ROUT and t != "retreat" and t != "unit":
			sqs.erase(sq)
			if peer > 0:
				w.send_msg_to(peer, "alert", "%s is routing - it won't take orders until it rallies." % sq.display_name())
	if not t in ["unit", "dismount", "stance", "roe", "prio", "pop_smoke"]:
		for sq: Variant in sqs:
			sq.order_n += 1
	# any order of your own to a delegated unit takes it back from the XO,
	# and he says so on the net (building and fire missions as much as moves);
	# standing orders (stance, fire discipline, target priority) and popping
	# smoke are only how they fight, and leave them with him
	if w.delegation and peer > 0 and not t in ["delegate", "take_back", "stance", "roe", "prio", "pop_smoke"]:
		w.delegation.release(sqs, vehs, "back under your command")
	if t != "dismount" and t != "pop_smoke":
		# a vehicle with a player at its controls is his: orders pass it by
		vehs = vehs.filter(func(v: Vehicle) -> bool: return not v.piloted)
	match t:
		"pilot":
			_pilot()
		"unpilot":
			_unpilot()
		"climb":
			_climb()
		"drop":
			_drop()
		"pilot_input":
			_pilot_input()
		"delegate":
			_delegate()
		"take_back":
			_take_back()
		"move":
			_move()
		"assault", "defend":
			_assault_or_defend()
		"dismount":
			_dismount()
		"stance", "roe", "prio":
			_standing()
		"pop_smoke":
			_pop_smoke()
		"unit":
			_unit()
		"attack":
			_attack()
		"stop":
			_stop()
		"retreat":
			_retreat()
		"build":
			_build()
		"build_many":
			_build_many()
		"fire_mission":
			_fire_mission()
		"work":
			_work()
		"demolish":
			_demolish()
		"detonate":
			_detonate()
		"enter":
			_enter()
		"sling":
			_sling()
		"rope":
			_rope()
		"board":
			_board()
		"throw":
			_throw()
		"support":
			_support()
		"train", "research", "cancel", "rally", "tunnel_exit":
			_building_order()
		"chat":
			_chat()


## The squads among these ids that this peer may command, each once.
static func squads_of(world: World, from_peer: int, ids: Array) -> Array:
	var out := []
	for id: Variant in ids:
		var sq: Squad = world.squads.get(int(id))
		if sq and world.can_command_unit(from_peer, sq.team, sq.owner) and not sq in out:
			out.append(sq)
	return out


## The vehicles among these ids that this peer may command, each once (never
## one that runs itself).
static func vehicles_of(world: World, from_peer: int, ids: Array) -> Array:
	var out := []
	for id: Variant in ids:
		var v: Variant = world.entities.get(int(id))
		if v is Vehicle and not v.is_auto() and world.can_command_unit(from_peer, v.team, v.owner_peer) and not v in out:
			out.append(v)
	return out


## How a battery's fire mission in a support call is laid: its sheaf and,
## for a line, where the line ends (Rules._battery_mission).
static func support_lay(order: Dictionary) -> Dictionary:
	var fm := {}
	if order.has("sheaf"):
		fm["sheaf"] = String(order.sheaf)
	if order.get("to") is Vector3:
		fm["to"] = order.to
	return fm


## Observer demo strikes: the host's own observer, or anyone watching an
## AI-only battle (never someone spectating a real match).
static func _demo_ok(world: World, from_peer: int) -> bool:
	if world.team_of_peer(from_peer) >= 0:
		return false
	if from_peer == 1 or from_peer == world.multiplayer.get_unique_id() and world.srv:
		return true
	for id: Variant in Net.players:
		if int(Net.players[id].team) >= 0:
			return false
	return true


## Take a vehicle's controls (see Pilot): any of your side's, the
## Ones that run themselves included
func _pilot() -> void:
	var seat: Variant = w.entities.get(int(d.get("vehicle", 0)))
	if seat is Vehicle and w.can_command_unit(peer, seat.team, seat.owner_peer) and w.pilot.take(peer, seat):
		if not seat.is_auto():
			w.take_command(peer, [], [seat])


## Hand a vehicle back; with none, the hands come off his commander
func _unpilot() -> void:
	if w.pilot.seats.has(peer):
		if w.pilot.can_leave(peer):
			w.pilot.leave(peer)
		else:
			w.send_msg_to(peer, "alert", "No bank within reach to step off onto.")
	else:
		w.pilot.free_body(peer)


## His commander up the tower at his feet, or (up one, or with no
## Target) down it again (Vantage, CommanderBody)
func _climb() -> void:
	var me := w.pilot.in_hand(peer)
	if me != null:
		var tw: Variant = w.entities.get(int(d.get("target", 0)))
		if me.perch >= 0 or me._down != null:
			if me.perch >= 0:
				me.release_mount()
		elif Vantage.is_vantage(tw) and tw.built and Defs.flat(Vantage.foot(tw) - me.position).length() < CommanderBody.REACH + 1.0:
			if Vantage.free_spot(tw, me.team) < 0:
				w.send_msg_to(peer, "alert", "No room up there, or the enemy holds it.")
			else:
				me.start_man(tw)
				me.stop_moving()
				w.stat("commander_climb")


## His commander, by parachute over that spot (or, with one on the
## Field already, back into him): see Pilot.drop
## With it comes what he took from the barracks ("kit", Loadout), kept for him
## (Pilot.kits); "from", the Barracks he walks out of instead of jumping.
func _drop() -> void:
	if d.has("kit"):
		w.pilot.kits[peer] = Loadout.clean(Loadout.rifle_of(team), d.kit)
	if w.mission and w.mission.content.trench:
		w.mission.content.trench.deploy(w.mission, peer)  # (there he goes in by trench, not by parachute)
	elif d.get("from") is int or d.get("from") is float:
		w.pilot.walk_out(peer, w.entity(int(d.from)) as Structure)
	elif d.get("pos") is Vector3:
		w.pilot.drop(peer, d.pos)


## The controls held as given until told otherwise: how a side's AI
## (and a test) flies what it has taken. A player's own hands come
## Tick by tick instead (Pilot._rpc_input).
func _pilot_input() -> void:
	if peer < 0:
		w.pilot.hold(peer, d)


## Hand them to the XO with an intent: hold a sector, take an
## Objective, screen, wait in reserve, ambush (see Delegation)
func _delegate() -> void:
	var kind := String(d.get("intent", ""))
	if w.delegation and peer > 0 and kind in Delegation.KINDS and d.has("pos"):
		var dsq := sqs.filter(func(q: Variant) -> Variant: return q.kind not in ["crew", "r_crew"])
		w.take_command(peer, dsq, vehs)
		w.delegation.assign(peer, team, kind, dsq, vehs, d.pos, d.get("face", Vector3.ZERO))


func _take_back() -> void:
	if w.delegation:
		if w.delegation.release(sqs, vehs, "back under your command").is_empty() and peer > 0:
			w.send_msg_to(peer, "info", "None of those were delegated.")


func _move() -> void:
	w.take_command(peer, sqs, vehs)
	var pos: Vector3 = d.pos
	var face: Vector3 = d.get("face", Vector3.ZERO)
	var mode: int = int(d.get("mode", 0))
	# dragged out by the player ("faced"): the vehicles are to end up
	# facing that way too, not just the men (see Vehicle.order_face)
	var vface := Defs.yaw_of(Defs.flat(face)) if bool(d.get("faced", false)) and face.length() > 0.1 else INF
	if face.length() < 0.1:
		var c := World.centroid_of(sqs, vehs)
		face = Defs.flat(pos - c).normalized() if c.distance_to(pos) > 1.0 else Vector3.FORWARD
	var side := face.cross(Vector3.UP).normalized()
	var n := sqs.size()
	for i in n:
		sqs[i].order_move(pos + side * (i - (n - 1) / 2.0) * 13.0, face, mode)
	# A shared travel order gives ground drivers the same pace setting as the walkers.
	var foot_mode := -1
	if not vehs.is_empty():
		for sq: Squad in sqs:
			if sq.members.any(func(man: Soldier) -> bool: return man.riding == null and man.can_take_orders()):
				foot_mode = clampi(mode, 0, Soldier.SPEEDS.size() - 1)
				break
	var m := vehs.size()
	var vslots := []
	for i in m:
		vslots.append(pos + side * (i - (m - 1) / 2.0) * 9.0 - face * (6.0 if n > 0 else 0.0))
	var ground := vehs.filter(func(v: Vehicle) -> bool: return not v.is_heli() and not v.is_boat() and not v.base() in ["supply", "uav", "attack_heli", "lift_heli"])
	if foot_mode < 0 and ground.size() >= 2 and ground.size() == m and World.centroid_of([], vehs).distance_to(pos) > 80.0:
		# a long drive: a column, in order of march (the one furthest
		# on leads), fanning out at the end from the outside in (see
		# Vehicle.order_column)
		ground.sort_custom(func(a: Vehicle, b: Vehicle) -> bool: return (a.position - pos).dot(face) > (b.position - pos).dot(face))
		var order := range(m)
		order.sort_custom(func(a: int, b: int) -> bool: return absf(a - (m - 1) / 2.0) > absf(b - (m - 1) / 2.0))
		var end := pos - face * (6.0 if n > 0 else 0.0)
		ground[0].order_column(null, ground[0], vslots[order[0]], end, vface)
		for i in range(1, m):
			ground[i].order_column(ground[i - 1], ground[0], vslots[order[i]], end, vface)
		w.stat("convoy")
	else:
		for i in m:
			vehs[i].order_move(vslots[i], foot_mode, vface)


func _assault_or_defend() -> void:
	w.take_command(peer, sqs, vehs)
	var apos: Vector3 = d.pos
	var aface: Vector3 = d.get("face", Vector3.ZERO)
	if aface.length() < 0.1:
		var ac := World.centroid_of(sqs, vehs)
		aface = Defs.flat(apos - ac).normalized() if ac.distance_to(apos) > 1.0 else Vector3.FORWARD
	var aside := aface.cross(Vector3.UP).normalized()
	var an := sqs.size()
	# "plain": straight at it, no base of fire and no flanking (a green
	# AI commander's attack: see CommanderAI._apply_skill)
	var plain: bool = d.get("plain", false)
	for i in an:
		var sp: Vector3 = apos + aside * (i - (an - 1) / 2.0) * 13.0
		if t == "assault":
			sqs[i].order_assault(sp, aface, an == 1 and not plain)
		else:
			sqs[i].order_defend(sp, aface)
	# several squads attacking together: one fixes the enemy, the rest flank
	if t == "assault" and an >= 2 and not plain:
		AttackPlan.make(w, sqs, apos, aface)
	var am := vehs.size()
	for i in am:
		var vp_v: Vector3 = apos + aside * (i - (am - 1) / 2.0) * 9.0 - aface * (6.0 if an > 0 else 0.0)
		if t == "assault":
			vehs[i].order_assault(vp_v)
		else:
			vehs[i].order_move(vp_v)


## Everyone, or "n" men, or squad "squad" (Vehicle.dismount)
func _dismount() -> void:
	w.take_command(peer, [], vehs)
	for v: Variant in vehs:
		v.dismount(int(d.get("n", 0)), int(d.get("squad", 0)))


## Standing orders: they stick through every other order until changed
## (Soldier.set_standing, Vehicle.set_standing); "v" is the setting
func _standing() -> void:
	var val := int(d.get("v", 0))
	var one: Variant = w.entities.get(int(d.get("soldier", 0)))
	if one is Soldier and t != "prio" and w.can_command_unit(peer, one.team, one.owner_peer):
		one.set_standing(t, val)
	if t != "prio":
		w.take_command(peer, sqs, [])
		for sq: Variant in sqs:
			sq.set_standing(t, val)
	if t != "stance":
		w.take_command(peer, [], vehs)
		for v: Variant in vehs:
			v.set_standing(t, val)


func _pop_smoke() -> void:
	for v: Variant in vehs:
		v.pop_smoke()


func _unit() -> void:
	var us: Variant = w.entities.get(int(d.get("soldier", 0)))
	if us is Soldier and w.can_command_unit(peer, us.team, us.owner_peer):
		if us.squad:
			if w.delegation and peer > 0:
				w.delegation.release([us.squad], [], "back under your command")
			w.take_command(peer, [us.squad], [])
		elif peer > 0 and us.owner_peer < 0:
			us.owner_peer = peer
			w.push_props(us, {"owner": peer})
		us.unit_order(d)


func _attack() -> void:
	var tgt: Entity = w.entities.get(int(d.get("target", 0)))
	if tgt and tgt.is_hostile_to(team):
		w.take_command(peer, sqs, vehs)
		for sq: Variant in sqs:
			sq.order_attack(tgt)
		for v: Variant in vehs:
			v.order_attack(tgt)


func _stop() -> void:
	w.take_command(peer, sqs, vehs)
	for sq: Variant in sqs:
		sq.order_stop()
	for v: Variant in vehs:
		v.order_stop()


func _retreat() -> void:
	w.take_command(peer, sqs, vehs)
	for sq: Variant in sqs:
		sq.order_retreat()
	for v: Variant in vehs:
		var f := w.rules.nearest_fob(team, v.position)
		if f:
			v.order_move(f.position + Vector3(w.rng.randf_range(-8, 8), 0, w.rng.randf_range(-8, 8)))


func _build() -> void:
	if w.rules.try_place(peer, team, String(d.kind), d.pos, float(d.get("yaw", 0.0)), sqs) != null:
		w.coop.deed(peer, "Placed %s" % String(Defs.BUILDINGS[String(d.kind)].name), d.pos)


func _build_many() -> void:
	var first := true
	var laid := 0
	var at := Vector3.ZERO
	for it: Variant in d.get("items", []):
		var sz := Vector3.ZERO
		if it.size() > 2 and Defs.BUILDINGS.has(String(d.kind)):
			sz = Vector3(clampf(float(it[2]), 1.5, 8.0), 3.0, (Defs.BUILDINGS[String(d.kind)].size as Vector2).y)
		if w.rules.try_place(peer, team, String(d.kind), it[0], float(it[1]), sqs, first, sz) != null:
			first = false
			laid += 1
			at = it[0]
	if laid > 0:
		w.coop.deed(peer, "Laid %d × %s" % [laid, String(Defs.BUILDINGS[String(d.kind)].name)], at)


func _fire_mission() -> void:
	var kind := String(d.get("kind", "he"))
	# how to lay it: a converged, open or linear sheaf, how many rounds (FireMission)
	var fm := {"sheaf": String(d.get("sheaf", "")), "rounds": int(d.get("rounds", 0))}
	if d.get("to") is Vector3:
		fm["to"] = d.to
	var pit: Variant = w.entities.get(int(d.get("building", 0)))
	if pit is Structure and pit.team == team:
		pit.queue_fire(d.pos, kind, peer, fm)
	for av: Variant in vehs:
		if av.vdef.has("art") and av.fire_queue.size() < 3:
			var gid := FireMission.gun_of_art(av.vdef.art)
			var dist: float = Defs.flat((d.pos as Vector3) - av.position).length()
			if not FireMission.in_range(gid, dist):
				w.send_msg(team, "info", "%s: out of range (%d-%d m)." % [av.display_name(), int(FireMission.gun(gid).min), int(FireMission.gun(gid).max)], av.position)
				continue
			w.take_command(peer, [], [av])
			av.fire_queue.append(FireMission.queue(w.combat.next_mission(), gid, d.pos, "he", fm))
			av.arty_t = minf(av.arty_t, w.time)
	w.take_command(peer, sqs, [])
	for sq: Variant in sqs:
		sq.order_fire_mission(d.pos, kind, fm)


func _work() -> void:
	var tgt: Entity = w.entities.get(int(d.get("target", 0)))
	var tst := tgt as Structure
	# (a bridge is anybody's to mend or finish, whoever began it)
	if tgt and (tgt.team == team or (tst and tst.skind == StructureKind.BRIDGE)):
		w.take_command(peer, sqs, [])
		for sq: Variant in sqs:
			sq.order_work(tgt)


## Engineers to blow a bridge, anybody's (Squad.order_demolish)
func _demolish() -> void:
	var br := w.entities.get(int(d.get("target", 0))) as Structure
	if br and br.can_demolish():
		var eng := sqs.filter(func(sq: Squad) -> bool: return sq.has_engineer())
		w.take_command(peer, eng, [])
		for sq: Squad in eng:
			sq.order_demolish(br, bool(d.get("hold", false)))


## A bridge rigged to blow (by this side) fired from the bank
func _detonate() -> void:
	var rb := w.entities.get(int(d.get("target", 0))) as Structure
	if rb and rb.skind == StructureKind.BRIDGE:
		rb.fire_charges(team)


func _enter() -> void:
	var st: Variant = w.entities.get(int(d.get("target", 0)))
	# (a tower anyone may climb, whoever built it: Vantage)
	if st is Structure and (st.team == team or Vantage.is_vantage(st)):
		w.take_command(peer, sqs, [])
		for sq: Variant in sqs:
			sq.order_enter(st)


func _sling() -> void:
	var sv: Variant = w.entities.get(int(d.get("target", 0)))
	if sv is Vehicle and sv.team == team:
		for v: Variant in vehs:
			if v.can_sling(sv):
				w.take_command(peer, [], [v, sv])
				v.order_sling(sv)
				break


## Transport helicopters put the men aboard down ropes from a hover
## Over the spot (Vehicle.order_rope); several take a spot each
func _rope() -> void:
	if d.has("pos"):
		var ropers := vehs.filter(func(v: Vehicle) -> Variant: return v.can_rope())
		w.take_command(peer, [], ropers)
		var then: Vector3 = d.assault if d.get("assault") is Vector3 else Vector3.INF
		for i in ropers.size():
			var rv: Vehicle = ropers[i]
			var abreast := Defs.flat(d.pos - rv.position).normalized().cross(Vector3.UP)
			rv.order_rope(d.pos + abreast * (i - (ropers.size() - 1) * 0.5) * 24.0, then)


func _board() -> void:
	var bv: Variant = w.entities.get(int(d.get("target", 0)))
	if bv is Vehicle and bv.team == team:
		w.take_command(peer, sqs, [])
		for sq: Variant in sqs:
			sq.order_board(bv)


func _throw() -> void:
	w.take_command(peer, sqs, [])
	for sq: Variant in sqs:
		sq.order_throw(d.pos, String(d.get("kind", "frag")))


func _support() -> void:
	if w.rules.call_support(peer, team, String(d.get("kind", "")), d.pos, d.get("dir", Vector3.ZERO), support_lay(d)):
		w.coop.deed(peer, "Called in %s" % String(Defs.SUPPORT[String(d.kind)].name), d.pos, true)


func _building_order() -> void:
	var st: Variant = w.entities.get(int(d.get("building", 0)))
	if not (st is Structure) or st.team != team:
		return
	var queued: int = st.queue.size()
	match t:
		"train":
			st.queue_item(peer, String(d.item))
			if st.queue.size() > queued:
				w.coop.deed(peer, "Training %s at %s" % [Defs.item_name(String(d.item)), st.display_name()], st.position)
		"research":
			st.queue_research(peer, String(d.item))
			if st.queue.size() > queued:
				w.coop.deed(peer, "Researching %s" % Defs.item_name(String(d.item)), st.position, true)
		"cancel":
			st.cancel_last(peer)
		"rally":
			st.rally = d.pos
		"tunnel_exit":
			var ex: Variant = w.entities.get(int(d.get("exit", 0)))
			if ex is Structure:
				w.rules.tunnel_exit(st, ex, peer)


func _chat() -> void:
	var txt := String(d.get("text", "")).strip_edges().substr(0, 200)
	if txt == "":
		return
	var pname := "AI"
	if Net.players.has(peer):
		pname = String(Net.players[peer].name)
	if bool(d.get("team_only", false)):
		w.send_msg(team, "chat", "[TEAM] %s: %s" % [pname, txt])
	else:
		w.send_msg(-1, "chat", "%s: %s" % [pname, txt])
