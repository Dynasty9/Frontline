class_name Nuke
extends RefCounted
## A tactical nuclear strike (Defs.SUPPORT "nuke" / "csat_nuke"), on the server.
##
## A low-yield warhead - a few hundred tonnes - on a ballistic missile from
## far behind the lines. Both sides see it launch: the radar warning is the
## whole of the other side's defence, and ten seconds is long enough for a
## squad on the edge that moves at once to get clear; at the heart of it,
## running only takes the edge off. Then the burst, in
## rings: the fireball, which nothing in the open lives through; the blast,
## which throws men down, flattens houses and overturns light vehicles (a
## wall or a trench between a man and the flash still saves some); the shock,
## which only rattles. What it leaves is fallout: ground that sickens anyone
## who stands on it, less as the minutes pass, until it's gone.
##
## Squads clear out of a zone on their own (SquadBrain.nuke_on_us), every
## route-finder steers round it (Rules._danger_maps) and the clients draw it
## on the map from Rules.team_summary ("nk").

const FLIGHT := 10.0  # s from the launch to the burst: the warning
const FIREBALL_R := 30.0  # nothing in the open lives inside this
const BLAST_R := 75.0  # men thrown down, buildings flattened, light vehicles wrecked
const SHOCK_R := 170.0  # felt: men flinch and duck, squads are shaken
const WARN_R := 100.0  # what a squad that hears the warning clears out of
const FALLOUT_R := 85.0  # the poisoned ground round ground zero
const FALLOUT_T := 150.0  # how long it stays poisoned (s)
const RAD_DPS := 6.0  # what a minute on ground zero takes out of a man, a second, at first
const RAD_EVERY := 2.0  # (s) how often the dose is counted
const LAUNCH_BACK := 900.0  # how far behind the lines the missile comes from
const TREE_REACH := 1.6  # trees are blown down this much further out than the blast ring
## What's left standing of a house inside the blast ring goes too (Nuke._raze):
## the walls, floors, roofs and yard walls. Heaps of rubble and burnt-out
## wrecks are all that's left.
const RAZED := ["house_wall", "floor", "roof", "roof_ladder", "low_wall", "tall_wall", "fence", "crates", "barricade", "camo_net", "watchtower", "mg_nest", "sandbags", "wire", "car"]

## What a burst batters but never brings down: a side's headquarters and the
## towns' dumps (a strike on the HQ would otherwise end a battle on its own),
## and the bridges the armies need to get anywhere.
const SURVIVE := ["depot", "town", "bridge", "field_bridge"]

const WARN := 0
const FALLOUT := 1

var world: World
## Each zone: [centre, radius, from, until, kind (WARN / FALLOUT), team that fired, who called it]
var zones: Array = []
var _rad_t := 0.0


func _init(w: World) -> void:
	world = w


## The missile is away: it's on everybody's radar from here.
func launch(team: int, pos: Vector3, dir: Vector3, by: int) -> void:
	var back := Vector3(0, 0, 1) if team == 0 else (Vector3(0, 0, -1) if team == 1 else -dir)
	var origin := pos + back * LAUNCH_BACK
	origin.y = 3.0
	world.spawn("projectile", {"ptype": ProjectileKind.NUKE, "team": team, "pos": origin, "origin": origin, "target": pos, "T": FLIGHT, "thrower": 0, "by": by})
	zones.append([Defs.flat(pos), WARN_R, world.time, world.time + FLIGHT + 1.0, WARN, team, by])
	world.stat("nuke_launch")


## The burst at ground zero `p`.
func detonate(p: Vector3, team: int, by: int) -> void:
	var gz := Defs.flat(p)
	world.stat("nuke_burst")
	var was: Array = world.battle.blame(by, team)
	world.note_heavy_impact(p)
	_hit_men(p)
	_hit_vehicles(p, team, by)
	_blasts.append(Blast.new(p, team, by, _in_reach(p)))
	for dr: Drone in world.drones.duplicate():
		if not dr.dead and Defs.flat(dr.position - p).length() < BLAST_R * 1.5:
			dr.shot_down()
	world.terrain.add_crater(p, 6.0)
	_shake_squads(p)
	world.battle.end_blame(was)
	# what everyone sees and hears (NukeFx), and the ground it leaves poisoned
	world.fx_event([Fx.NUKE, Vector3(p.x, world.ground_y(p), p.z)])
	for i in range(zones.size() - 1, -1, -1):
		if int(zones[i][4]) == WARN and Defs.flat(zones[i][0] - gz).length() < 1.0:
			zones.remove_at(i)
	zones.append([gz, FALLOUT_R, world.time, world.time + FALLOUT_T, FALLOUT, team, by])
	world.send_msg(-1, "alert", "Nuclear detonation at %s. Fallout: keep clear for %d minutes." % [Defs.grid_ref(p), int(ceil(FALLOUT_T / 60.0))], p)


## The men: the fireball takes everyone it reaches in the open; in the blast
## ring something solid between him and the flash (a wall, a trench) is the
## difference between thrown down and torn apart.
func _hit_men(p: Vector3) -> void:
	for s in world.soldiers_near(p, SHOCK_R):
		if s.life == Soldier.Life.HIDDEN or s.life == Soldier.Life.DEAD:
			continue
		var c: Vector3 = s.center_point()
		var d := Defs.flat(c - p).length()
		var away := Defs.flat(c - p).normalized() if d > 0.1 else Vector3.FORWARD
		if d < FIREBALL_R:
			s.take_damage(5000.0, null, away, "explosion")
			continue
		if d < BLAST_R:
			var f := 1.0 - (d - FIREBALL_R) / (BLAST_R - FIREBALL_R)
			var dmg := lerpf(55.0, 450.0, f)
			var shelter := 1.0
			if world.terrain.in_trench(s.position):
				shelter = 0.3
			elif world.combat.line_blocked(p + Vector3(0, 6.0, 0), c):
				shelter = 0.45
			s.take_damage(dmg * shelter * world.terrain.blast_mul(s.position), null, away, "explosion")
			if s.life == Soldier.Life.ALIVE and shelter >= 1.0:
				s.fling_from(p, 4.0 + 10.0 * f)
		if s.life == Soldier.Life.ALIVE:
			s.add_suppression(100.0 * (1.0 - d / SHOCK_R) + 20.0, p)
			s.flinch_from(p, d, SHOCK_R)


## The vehicles: inside the fireball nothing survives; in the blast ring
## the light ones go over and burn, armour is battered.
func _hit_vehicles(p: Vector3, team: int, by: int) -> void:
	for v in world.vehicles_near(p, BLAST_R + 6.0):
		if v.gone:
			continue
		var dv := Defs.flat(v.position - p).length()
		if dv < FIREBALL_R:
			v.take_damage(v.max_hp * 4.0 + 5000.0, null)
		else:
			v.explosion_hit(p, {"dmg": 2200.0, "radius": BLAST_R, "veh_mult": 1.0, "size": 6.0, "team": team, "by": by})


## The shock on its way out over the trees and buildings round a burst. A town
## and its trees are several hundred of them, and bringing them all down in the
## tick of the burst held up the battle for half a second. So they go nearest
## first, a few a tick, while the flash and the fireball swell over them.
## They're counted, not timed: a seed's battle goes the same whatever the
## computer.
class Blast:
	var p: Vector3
	var team: int
	var by: int
	var left: Array[Structure]  # still to be reached, the nearest last
	var step: int  # how many it reaches a tick

	func _init(at: Vector3, side: int, owner: int, reach: Array[Structure]) -> void:
		p = at
		team = side
		by = owner
		left = reach
		step = maxi(PER_TICK, ceili(float(reach.size()) / MOST_TICKS))


const PER_TICK := 16
const MOST_TICKS := 30  # (over a thick wood it takes more a tick rather than more than a second)
var _blasts: Array[Blast] = []


## The trees and buildings the blast may reach, the nearest last.
func _in_reach(p: Vector3) -> Array[Structure]:
	var out: Array[Structure] = []
	for st: Structure in world.structures_near(p, BLAST_R * TREE_REACH + 4.0):
		if st.gone:
			continue
		var sd := _distance(st, p)
		# (a tree is blown down well beyond where a house still stands)
		if sd <= BLAST_R or (st.skind == StructureKind.TREE and sd < BLAST_R * TREE_REACH):
			out.append(st)
	out.sort_custom(func(a: Structure, b: Structure) -> bool:
		var da := _reached_at(a, p)
		var db := _reached_at(b, p)
		return da > db if da != db else a.eid > b.eid)
	return out


static func _distance(st: Structure, p: Vector3) -> float:
	return Defs.flat(st.position - p).length() - st.radius * 0.5


## How far out the blast gets to it. A roof goes with the first of the walls
## under it: left up until the blast was at its middle, it would go dark as
## each wall was hit, and every player's computer build it again for that,
## only for it to fall a moment later.
static func _reached_at(st: Structure, p: Vector3) -> float:
	var d := Defs.flat(st.position - p).length()
	return d - st.radius if st.skind == StructureKind.ROOF else d


## A tick of a blast: the next few it reaches; then, once it has passed, the
## cars thrown, the fires lit and what's left swept away. True when it's done.
func _spread(b: Blast) -> bool:
	var was: Array = world.battle.blame(b.by, b.team)
	# (trees stand close: each shades the same ground as the next, and the
	# routes over it are worked out again once for all that fall this tick)
	world.terrain.hold_nav()
	for i in mini(b.step, b.left.size()):
		var st: Structure = b.left.pop_back()
		if not is_instance_valid(st) or st.gone:
			continue
		_hit_building(st, b.p)
		# (cars and crates are thrown before they're swept away: _toss)
		if not st.gone and not st.skind in [StructureKind.CAR, StructureKind.CRATES] and _razed(st, b.p):
			_raze(st)
	world.terrain.release_nav()
	var done := b.left.is_empty()
	if done:
		_toss(b.p)
		_set_alight(b.p)
		_sweep.call_deferred(b.p)  # (after what the blast brought down has fallen)
	world.battle.end_blame(was)
	return done


## One tree or building as the blast gets to it: flattened in the fireball,
## holed and burning in the blast ring.
func _hit_building(st: Structure, p: Vector3) -> void:
	st.hit_from = p
	if st.skind == StructureKind.TREE:
		st.take_damage(st.max_hp * 2.0 + 500.0, null)
		return
	var sd := _distance(st, p)
	st.hole_from = p
	var k := clampf(1.0 - maxf(0.0, sd - FIREBALL_R) / (BLAST_R - FIREBALL_R), 0.1, 1.0)
	var sdmg: float = (st.max_hp * 1.5 + 2000.0) if sd < FIREBALL_R else 3000.0 * k * k
	if st.skind in SURVIVE:
		sdmg = minf(sdmg, st.hp - st.max_hp * 0.4)  # (battered, never one press of a button that ends the battle)
	if sdmg > 0.0:
		st.take_damage(sdmg, null)


func _toss(p: Vector3) -> void:
	for st: Structure in world.structures_near(p, BLAST_R):
		if not st.gone and st.skind in [StructureKind.CAR, StructureKind.CRATES]:
			st.toss_from(p, 22.0)  # (thrown as a shell's blast throws them a few metres off)


## The heat: whatever will burn catches, and the grass round the fireball.
func _set_alight(p: Vector3) -> void:
	world.fires.blast(p, 2.2, BLAST_R)
	for i in 6:
		var a := TAU * (float(i) + world.rng.randf() * 0.6) / 6.0
		var fp := p + Vector3(cos(a), 0, sin(a)) * world.rng.randf_range(FIREBALL_R * 0.8, BLAST_R * 0.8)
		if world.fires._grass_at(fp):
			world.fires.start_patch(fp, world.rng.randf_range(3.0, 5.0), world.rng.randf_range(25.0, 45.0), 0)


## Every squad within sight of it is shaken, whoever's it is.
func _shake_squads(p: Vector3) -> void:
	for sq: Squad in world.squads.values():
		if sq.members.is_empty() or sq.morale < 0.0:
			continue
		var dq := Defs.flat(sq.centroid() - p).length()
		if dq < SHOCK_R * 2.0:
			sq.morale = maxf(0.0, sq.morale - lerpf(35.0, 10.0, dq / (SHOCK_R * 2.0)))


## Inside the blast ring nothing is left standing: whatever of a house the
## blast didn't bring down is swept away to low heaps of rubble, the ground
## round it a wasteland. (The real thing leaves foundations and a carpet of
## brick a man's knee high where a street was.)
func _razed(st: Structure, p: Vector3) -> bool:
	return st.skind in RAZED and Defs.flat(st.position - p).length() <= BLAST_R


func _sweep(p: Vector3) -> void:
	for st: Structure in world.structures_near(p, BLAST_R + 6.0):
		if not st.gone and _razed(st, p):
			_raze(st)


func _raze(st: Structure) -> void:
	if st.skind == StructureKind.HOUSE_WALL and st.size.x > 1.5:
		world.spawn("structure", {"skind": "rubble", "pos": st.position, "yaw": st.yaw, "size": Vector3(st.size.x * 0.8, st._rubble_of(), 1.2)})
	elif st.skind == StructureKind.CAR:
		world.spawn("structure", {"skind": "wreck", "pos": st.position, "yaw": st.yaw, "variant": 6})
	world.fx_event([Fx.DEBRIS, st.position + Vector3(0, 1.0, 0), Color(0.14, 0.13, 0.12), 6])
	world.despawn(st)
	world.stat("nuke_razed")


func tick(dt: float) -> void:
	for i in range(_blasts.size() - 1, -1, -1):
		if _spread(_blasts[i]):
			_blasts.remove_at(i)
	if zones.is_empty():
		return
	for i in range(zones.size() - 1, -1, -1):
		if world.time > float(zones[i][3]):
			zones.remove_at(i)
	_rad_t -= dt
	if _rad_t > 0.0:
		return
	_rad_t = RAD_EVERY
	# the dose: worst at ground zero and in the first minute, gone at the edge
	for z: Array in zones:
		if int(z[4]) != FALLOUT:
			continue
		var c: Vector3 = z[0]
		var r := float(z[1])
		var age := (world.time - float(z[2])) / FALLOUT_T
		var dps := RAD_DPS * (1.0 - 0.75 * age)
		var was: Array = world.battle.blame(int(z[6]), int(z[5]))
		for s in world.soldiers_near(c, r):
			if s.life != Soldier.Life.ALIVE and s.life != Soldier.Life.DOWNED:
				continue
			var d := Defs.flat(s.position - c).length()
			if d < r:
				s.take_damage(dps * RAD_EVERY * (1.0 - 0.7 * d / r), null, Vector3.ZERO, "radiation")
				world.stat("nuke_dose")
		world.battle.end_blame(was)


## The worst zone `p` is in, `margin` metres widened: [centre, radius, kind],
## or [] if it's clear. A squad uses it to get out (SquadBrain.nuke_on_us).
func zone_at(p: Vector3, margin := 0.0) -> Array:
	var best: Array = []
	for z: Array in zones:
		var d := Defs.flat(p - (z[0] as Vector3)).length()
		if d < float(z[1]) + margin and (best.is_empty() or int(z[4]) == WARN):
			best = [z[0], float(z[1]), int(z[4])]
	return best


## The zones as the clients draw them: [x, z, radius, until, kind].
func summary() -> Array:
	var out := []
	for z: Array in zones:
		out.append([(z[0] as Vector3).x, (z[0] as Vector3).z, float(z[1]), float(z[3]), int(z[4])])
	return out
