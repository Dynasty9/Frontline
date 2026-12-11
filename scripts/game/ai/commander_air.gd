class_name CommanderAir
extends RefCounted
## The AI commander's air operations: recon flights when the picture is thin,
## paratroopers onto a lightly held town too far forward to walk to, lift
## helicopters slinging vehicles up to the front FOB, and troop helicopters
## putting their men down the ropes short of an objective. Everything here is
## orders through the commander's command net (CommanderAI._cmd).

const ROPE_SHORT := 60.0  # how far short of the objective the ropes go down

var ai: CommanderAI
var world: World
var team := 0
var _recon_t := 150.0  # when it next looks at sending a recon flight
var _para_t := 320.0  # when it next looks at a paradrop
var _sling_t := 0.0  # when it next looks at the lift helicopters


func _init(commander: CommanderAI) -> void:
	ai = commander
	world = commander.world
	team = commander.team


## When the picture is thin - an attack about to go in on ground it can't see,
## or next to nothing of the enemy in sight - the AI sends a recon flight over:
## a pass along its axis of advance, or a drone to watch the objective. What
## it sees goes on the danger maps and to the guns like anything else spotted.
## Sparingly: at most one every two and a half minutes, and only with supply to
## spare (the men and the next FOB come first).
func recon() -> void:
	var t := world.time
	if t < _recon_t or not ai.scouts:
		return
	_recon_t = t + 20.0
	var kinds := []
	for k: Variant in Defs.supports_for(team):
		if Defs.SUPPORT[k].get("recon", false) and world.rules.support_left(team, k) <= 0.0 and world.rules.supply_total(team) >= int(Defs.SUPPORT[k].cost) + 200 + ai.economy.fob_reserve():
			kinds.append(k)
	var front := ai._front_fob()
	if kinds.is_empty() or front == null:
		return
	var tgt := front.position + ai._enemy_dir() * 170.0
	var seen := 0
	if ai.attack_target and not ai.attack_target.gone:
		if world.time - ai.last_wave_t > 60.0 and ai._idle_count() < 2:
			return  # no attack in hand: no need to look yet
		tgt = ai.attack_target.position
		for s in world.soldiers_near(tgt, 70.0):
			if s.team != team and s.team >= 0 and s.life == Soldier.Life.ALIVE and s.visible_to_team(team):
				seen += 1
	else:
		for s in world.soldiers:
			if s.team != team and s.team >= 0 and s.life == Soldier.Life.ALIVE and s.visible_to_team(team):
				seen += 1
				if seen >= 6:
					break
	if seen >= (4 if ai.attack_target else 6):
		return  # it can see well enough
	var k: String = kinds[ai.rng.randi() % kinds.size()]
	ai._cmd({"t": "support", "kind": k, "pos": tgt, "dir": Defs.flat(tgt - front.position).normalized()})
	world.stat("ai_recon")
	_recon_t = t + ai.recon_gap


## Paratroopers go where the trucks and the helicopters can't yet: onto a town
## or village that isn't ours, too far forward to walk a squad to in good
## time, and lightly held - nobody much seen there, no armour, and above all
## no anti-aircraft gun on the way in, since a transport is the easiest
## aircraft on the field to shoot down. The squad that lands is one more of
## the company's, and the nearest to the town, so holding it falls to them
## (_towns). Sparingly, and only with supply to spare.
func paradrop() -> void:
	var t := world.time
	if t < _para_t or not ai.scouts:
		return
	_para_t = t + 15.0
	var kind := ""
	for k: Variant in Defs.supports_for(team):
		if Defs.SUPPORT[k].has("drop") and world.rules.support_left(team, k) <= 0.0 and world.rules.supply_total(team) >= int(Defs.SUPPORT[k].cost) + 120 + ai.economy.fob_reserve():
			kind = k
			break
	var hq: Structure = world.rules.depots[team]
	if kind == "" or hq == null or hq.gone:
		return
	var enemy := 1 - team
	var best: Structure = null
	var bs := -1e9
	var bdir := Vector3.ZERO
	for tn: Variant in world.rules.towns():
		if tn.team == team:
			continue
		var d := ai._dist_from(team, tn.zone_c)
		var de := ai._dist_from(enemy, tn.zone_c)
		if d < 140.0 or de < 110.0:
			continue  # near enough to walk to, or right under their base
		var dir := Defs.flat(tn.zone_c - hq.position).normalized()
		if not drop_zone_ok(tn.zone_c, dir):
			continue
		var s := minf(d, 400.0) * 0.2 + minf(de, 300.0) * 0.1 + (40.0 if tn.team == enemy else 0.0) + (30.0 if tn.variant == 1 else 0.0)
		if s > bs:
			bs = s
			best = tn
			bdir = dir
	if best == null:
		return
	ai._cmd({"t": "support", "kind": kind, "pos": world.nav.nearest_walkable(best.zone_c), "dir": bdir})
	world.stat("ai_paradrop")
	_para_t = t + 90.0


## Is `c` somewhere to drop men, run in along `dir`? Not onto more than a
## couple of the enemy that we can see, not beside his armour or his guns,
## and with no anti-aircraft vehicle in reach of the drop or of the last few
## hundred metres of the run-in.
func drop_zone_ok(c: Vector3, dir: Vector3) -> bool:
	var men := 0
	for s in world.soldiers_near(c, 60.0):
		if s.team != team and s.team >= 0 and s.life == Soldier.Life.ALIVE and s.visible_to_team(team):
			men += 1
	if men > 2:
		return false
	for st: Variant in world.structures_near(c, 55.0):
		if st.team >= 0 and st.team != team and ((st.seen_mask >> team) & 1) == 1 and st.skind in [StructureKind.HMG_NEST, StructureKind.MG_NEST, StructureKind.BUNKER, StructureKind.WATCHTOWER]:
			return false
	for v in world.vehicles:
		if v.team == team or v.team < 0 or v.gone or not v.visible_to_team(team):
			continue
		var to: Vector3 = Defs.flat(v.position - c)
		if to.length() < 80.0:
			return false  # anything with a gun on it, on the drop zone
		if v.vdef.get("aa", false) or v.sam_left > 0:
			# off the track, or short of it: within reach of the transport as it comes
			var along := clampf(to.dot(dir), -320.0, 60.0)
			if (to - dir * along).length() < 190.0:
				return false
	return true


## Troop helicopters in an attack don't land on the objective: the ground by
## a base or a town is built on, and setting down, emptying and lifting off
## again under its guns takes far longer than a hover. Their men go down the
## ropes short of it and attack from there (elsewhere, at the front FOB, they
## land as before). Returns the helicopters sent.
func air_assault(vehs: Array, objective: Vector3, dir: Vector3) -> Array:
	var ids := []
	for v: Vehicle in vehs:
		if v.can_rope() and not v.troop_lift.roping():
			ids.append(v.eid)
	if not ids.is_empty():
		ai._cmd({"t": "rope", "vehicles": ids, "pos": objective - dir * ROPE_SHORT, "assault": objective})
		world.stat("ai_fast_rope")
	return ids


## Sling loads: an idle lift helicopter picks up a vehicle that's sitting
## about far behind the front and sets it down at the front FOB - across the
## river, over the roads the enemy has cut - then flies home.
func sling_loads(lifters: Array, front: Structure) -> void:
	if front == null or world.time < _sling_t:
		return
	_sling_t = world.time + 6.0
	for h: Variant in lifters:
		if h.sling_cargo != null:
			if h.lift_phase == TroopLift.Phase.CLIMB and h.lift_dest == Vector3.INF and h.position.y > 10.0:
				h.order_move(front.position - ai._enemy_dir() * 14.0 + Vector3(ai.rng.randf_range(-12, 12), 0, 0))
				world.stat("ai_sling_carry")
			continue
		if h.sling_target == null and h.lift_phase == TroopLift.Phase.CLIMB and h.lift_dest == Vector3.INF and h.position.y > 10.0:
			# load delivered: home to the pad
			var home: Structure = h.heli_home if h.heli_home and not h.heli_home.gone else front
			h.order_move(home.position)
			continue
		if h.sling_target != null or h.lift_phase != TroopLift.Phase.GROUNDED:
			continue
		var best: Vehicle = null
		var bd := 220.0
		for v in world.vehicles:
			if v.team != team or v.owner_peer != ai.peer or v.gone or not h.can_sling(v) or v.path_i < v.path.size():
				continue
			var d := Defs.flat(v.position - front.position).length()
			if d > bd:
				bd = d
				best = v
		if best:
			h.order_sling(best)
			world.stat("ai_sling_pickup")
