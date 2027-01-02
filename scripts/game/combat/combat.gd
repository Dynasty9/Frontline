class_name Combat
extends RefCounted
## Server-side ballistics, line of sight, explosions and cover evaluation.
## All "is this cover?" answers come from raycasts against the real
## collision shapes of walls, crates, cars, wrecks, windows and vehicles.

const MASK := 2 | 4
const SUPP_R := 3.0
const MG_COVER_R := 9.0  # how far off his place a tripod gunner goes to set the gun down on cover (m)  # how wide of its line a round cracks past near enough to make a man duck (m)

var world: World
var _space: PhysicsDirectSpaceState3D
var _space_frame := -1
var _reveal := {}  # eid -> time
var _cannon_rounds: Array[Dictionary] = []
var standing: RefCounted  # the native copy of the world's index of structures (StructureSearch), or null


func _init(w: World) -> void:
	world = w
	standing = StructureSearch.grid_for(w)
	if _smoke_set and ClassDB.class_exists("SightLines"):
		_sight = ClassDB.instantiate("SightLines")
		if not _sight.hold(ground_blocks, _smoke_set, MASK):
			_sight = null
		else:
			_sight.set_ready(_look_ready)


func space() -> PhysicsDirectSpaceState3D:
	var f := Engine.get_physics_frames()
	if f != _space_frame or _space == null:
		_space = world.get_world_3d().direct_space_state
		_space_frame = f
	return _space


var _q := PhysicsRayQueryParameters3D.new()
var _no_ex: Array[RID] = []
## Where the last ray stopped. One query object and one answer, reused for
## every ray (hundreds a tick): the physics fills this in place
## (intersect_ray_into) rather than building a Dictionary for each line, and
## most lines asked about are only ever asked "is it open?".
var _hit := PhysicsIntersectRayResult3D.new()


func _aim(from: Vector3, to: Vector3, ex: Array) -> void:
	_q.from = from
	_q.to = to
	_q.collision_mask = MASK
	if ex.is_empty():
		_q.exclude = _no_ex
	else:
		var t: Array[RID] = []
		t.assign(ex)
		_q.exclude = t


## What stops a line from `from` to `to`: the ground's answer if a hill or a
## trench's lip comes first, else the body it strikes (position, normal,
## collider, shape), else {}. A caller that only wants to know whether the
## line is open asks `line_blocked`, which builds no answer at all.
func ray(from: Vector3, to: Vector3, ex: Array = []) -> Dictionary:
	_aim(from, to, ex)
	var struck := space().intersect_ray_into(_q, _hit)
	if world.terrain != null:
		var ground: Dictionary = world.terrain.ray_ground(from, _hit.position if struck else to)
		if not ground.is_empty():
			return ground
	if not struck:
		return {}
	return {"position": _hit.position, "normal": _hit.normal, "collider": _hit.collider, "shape": _hit.collider_shape}


## Is anything (a wall, a vehicle, the ground) in the way? The same answer as
## `not ray(...).is_empty()`: a body struck closes the line whether or not the
## ground rises before it, and only an open line has the ground to ask about.
func line_blocked(from: Vector3, to: Vector3, ex: Array = []) -> bool:
	_aim(from, to, ex)
	return space().intersect_ray_into(_q, _hit) or ground_blocks(from, to)


## Where a line from `from` to `to` stops (ray's position), or Vector3.INF if
## it is open.
func ray_stop(from: Vector3, to: Vector3, ex: Array = []) -> Vector3:
	_aim(from, to, ex)
	var struck := space().intersect_ray_into(_q, _hit)
	var end := _hit.position if struck else to
	if world.terrain != null:
		var ground: Dictionary = world.terrain.ray_ground(from, end)
		if not ground.is_empty():
			return ground.position
	return end if struck else Vector3.INF


func ent_of(col: Variant) -> Entity:
	if col is Structure:
		return world.entity((col as Structure).eid)  # (its body is the physics server's own: StructureBody)
	if col == null or not (col is Object) or not col.has_meta("eid"):
		return null
	return world.entity(int(col.get_meta("eid")))


## The ground (a hill, a ridge, a trench's lip) stands between a and b.
func ground_blocks(a: Vector3, b: Vector3) -> bool:
	return world.terrain != null and not world.terrain.ray_ground(a, b).is_empty()


## Every sight line asks this, a few hundred a tick in a big fight with a
## dozen screens out, so the test is written out here (Defs.seg_sphere's sums,
## in the same order) and a cloud nowhere near the line's box is passed over
## on a few comparisons. The clouds are copied out of the smoke rounds and the
## fires into flat lists the first time a line is asked about after one of them
## changed (a round's cloud grows or thins once a tick, on its own step; see
## smoke_changed), so a line asks no round for its place or its size: in a
## smoky fight that was most of the cost. Most lines asked about in a smoky
## fight are closed by the same cloud as the last one (a screen across the
## front hides every man behind it from every man in front), so that cloud is
## tried first: the answer is the same whichever cloud is found to close it.
var _smoke_hit := -1  # the cloud that closed the last closed line, as its place in the lists below
var _smoke_c := PackedVector3Array()  # each cloud's middle
var _smoke_r := PackedFloat32Array()  # and its radius
var _smoke_stale := true
var _smoke_tick := -1  # the sim tick and the physics frame the lists were made on
var _smoke_frame := -1
## (with the native library) the clouds again, and the test put to them there
var _smoke_set: RefCounted = ClassDB.instantiate("SmokeSet") if ClassDB.class_exists("SmokeSet") else null
## (with the native library) can_see_from's look, the smoke, the ray and the
## ground asked in one call, with its own query (SightLines)
var _sight: SightLines = null
var _sight_space: PhysicsDirectSpaceState3D  # the physics world it was last handed


## A smoke round's cloud or a fire's smoke has grown, thinned, moved, come or
## gone: the next line asked about copies the clouds out afresh.
func smoke_changed() -> void:
	_smoke_stale = true
	if _sight:
		_sight.stale()


## The clouds copied out afresh if anything changed since; whether there are
## any.
func _smoke_ready() -> bool:
	if _smoke_stale or _smoke_tick != world.sim_ticks or _smoke_frame != Engine.get_physics_frames():
		_smoke_lists()
	return not _smoke_r.is_empty()


func _smoke_lists() -> void:
	_smoke_stale = false
	_smoke_tick = world.sim_ticks
	_smoke_frame = Engine.get_physics_frames()
	_smoke_c.clear()
	_smoke_r.clear()
	for p: Projectile in world.smoke_projectiles:
		var r := p.smoke_r
		if r > 0.8:
			_smoke_c.append(p.position + Vector3(0, 1.4, 0))
			_smoke_r.append(r)
	# the smoke rolling off a big fire is as good as a screen
	for sm: Array in world.fires.smokes:
		_smoke_c.append(sm[0])
		_smoke_r.append(sm[1])
	if _smoke_set:
		_smoke_set.set_clouds(_smoke_c, _smoke_r)


func smoke_blocks(a: Vector3, b: Vector3) -> bool:
	if not _smoke_ready():
		return false
	if _smoke_set:
		return _smoke_set.blocks(a, b)
	return _smoke_blocks_script(a, b)


## smoke_blocks' test in script: what the native SmokeSet does (the same sums
## in the same widths), and what is done without it.
func _smoke_blocks_script(a: Vector3, b: Vector3) -> bool:
	var ab := b - a
	var l2 := ab.length_squared()
	var lo := a.min(b)
	var hi := a.max(b)
	var n := _smoke_r.size()
	var first := _smoke_hit
	if first >= 0 and first < n:
		var c := _smoke_c[first]
		var r := _smoke_r[first]
		if not (c.x + r < lo.x or c.x - r > hi.x or c.z + r < lo.z or c.z - r > hi.z or c.y + r < lo.y or c.y - r > hi.y) and _seg_dist(c, a, ab, l2) < r:
			return true
	var i := 0
	for c: Vector3 in _smoke_c:
		var r := _smoke_r[i]
		if not (c.x + r < lo.x or c.x - r > hi.x or c.z + r < lo.z or c.z - r > hi.z or c.y + r < lo.y or c.y - r > hi.y) and i != first and _seg_dist(c, a, ab, l2) < r:
			_smoke_hit = i
			return true
		i += 1
	return false


## Defs.dist_point_segment with the segment's sums done once by the caller.
static func _seg_dist(c: Vector3, a: Vector3, ab: Vector3, l2: float) -> float:
	if l2 < 0.0001:
		return c.distance_to(a)
	var t := clampf((c - a).dot(ab) / l2, 0.0, 1.0)
	return c.distance_to(a + ab * t)


func clear_line(a: Vector3, b: Vector3, ex: Array = []) -> bool:
	# Smoke first: it is a few sums in script, a ray is a trip into the physics
	# world, and either one closes the line.
	if smoke_blocks(a, b):
		return false
	return not line_blocked(a, b, ex)


## The nearest hostile man standing in a sight line, nearer than `far`: a
## soldier is no body the physics rays can strike, so a player's sight (his
## rifle's, a vehicle's gun) asks this as well as `ray`. A man is "in" the line
## when he is within `assist` of it, plus `spread` for every metre out (a
## gunner's sight is magnified; a man far off is as easy to lay on as a near
## one). [along the line (m), the soldier] or [] for nobody.
func man_on_line(from: Vector3, dir: Vector3, far: float, team: int, assist: float, spread := 0.0, skip: Entity = null) -> Array:
	var best := far
	var what: Soldier = null
	for o: Soldier in world.soldiers_near(from + dir * (far * 0.5), far * 0.5 + assist + spread * far + 1.0):
		if o == skip or o.gone or not o.is_hostile_to(team) or o.life == Soldier.Life.DEAD or o.life == Soldier.Life.HIDDEN:
			continue
		if is_instance_valid(o.riding):
			continue  # (a man aboard is behind his vehicle's plates: the hull is what's hit)
		var c := o.center_point()
		var along := (c - from).dot(dir)
		if along < 0.5 or along >= best:
			continue
		if (from + dir * along).distance_to(c) <= assist + spread * along + (0.35 if o.posture == Soldier.Post.STAND else 0.0):
			best = along
			what = o
	return [] if what == null else [best, what]


## Can a man with his eye at `eye` see any part of `e` that shows (its
## exposed points)? `ex`: the bodies the line passes through (the looker's own
## vehicle). Smoke first, as clear_line asks it: a few sums, where a ray is a
## trip into the physics world, and either one closes the line. Then the body
## the line strikes, and only if it strikes none, the ground.
##
## Nothing is remembered between looks. A wall that closed a line last time
## would close it again, but proving the wall unmoved (its body, its shape,
## its place, its size, still in the physics) took more reads than the rays it
## saved: in a big fight most lines are asked about once, from a moving eye or
## at a moving man.
func can_see_from(eye: Vector3, e: Entity, ex: Array) -> bool:
	if _sight and ex.is_empty():
		_hand_space()
		if e is Vehicle:
			var v := e as Vehicle
			return _sight.sees_vehicle(eye, v.position, v.rotation.y, v.body.get_rid() if v.body else RID(), _smoke_ready())
		if e is Soldier:
			return _sight.sees_man(eye, (e as Soldier).body, _smoke_ready())
		return _sight.sees_points(eye, e.exposed_points(), _smoke_ready())
	var own := e.get_exclude()
	_aim(eye, eye, own if ex.is_empty() else (ex if own.is_empty() else ex + own))
	var sight_space := space()
	for pt: Vector3 in e.exposed_points():
		if smoke_blocks(eye, pt):
			continue
		_q.to = pt
		if not sight_space.intersect_ray_into(_q, _hit) and not ground_blocks(eye, pt):
			return true
	return false


## A man's look round (Soldier._scan): can_see_from(eye, e, ex) of each of the
## first LOOKS of `found` (as Soldier.scan_candidates lists them), as a bit for
## each, the first the lowest. The physics world and the smoke are the same for
## all of them, so they're made ready once: some 50 men a tick look round in a
## big fight, at half a dozen things each.
const LOOKS := 7

func look_round(eye: Vector3, found: Array, ex: Array) -> int:
	var seen := 0
	var n := mini(found.size(), LOOKS)
	if _sight == null or not ex.is_empty():
		for i in n:
			if can_see_from(eye, found[i][1], ex):
				seen |= 1 << i
		return seen
	if n == 0:
		return 0
	_hand_space()
	var smoky := _smoke_ready()
	for i in n:
		var e: Entity = found[i][1]
		# (a man by what shows of him as his native row has it, as can_see_from
		# asks: no point array made here; the same points)
		var s := e as Soldier
		if s != null:
			if _sight.sees_man(eye, s.body, smoky):
				seen |= 1 << i
			continue
		var v := e as Vehicle
		if v != null:
			if _sight.sees_vehicle(eye, v.position, v.rotation.y, v.body.get_rid() if v.body else RID(), smoky):
				seen |= 1 << i
		elif _sight.sees_points(eye, e.exposed_points(), smoky):
			seen |= 1 << i
	return seen


## (with the native library and its perception index) Soldier._scan_work for
## a man on foot, in one native call: his contacts picked, the first LOOKS of
## them looked at, and each one seen scored (SightLines.search). Answers the
## nearest contact's distance squared, the id of the one he'd take (-1 none)
## and the ids of those he sees, in order; or nothing if the script must look.
func search(man: Soldier, eye: Vector3, sight: float, night: float, target: Entity, rockets: bool, ap: bool) -> PackedFloat64Array:
	if world.perception != _search_index or world.rules != _search_rules:
		_search_index = world.perception
		_search_rules = world.rules
		_sight.set_world(world.perception, world.entities, world.rules.seen_in_dark if world.rules else Callable())
	return _sight.search(eye, man.position, man.team, sight, night, world.time, target.eid if target else -1, rockets, ap)


var _search_index: RefCounted  # the perception index the native search was handed
var _search_rules: RefCounted  # and the rules it asks about the dark


## What a native search asks before its first look (and only if it has one
## to make; once a tick, and again after smoke_changed): the physics world,
## and whether there is smoke. (It answers them rather than hand them over:
## the search is under way, and the SightLines can't be called into until
## it's done.)
func _look_ready() -> Array:
	return [space(), _smoke_ready()]


func can_search() -> bool:
	return search_native and _sight != null and world.perception != null


## (for the tests) false: every look round is the script's own
var search_native := true


## The physics world the native look asks, for this physics frame.
func _hand_space() -> void:
	var sp := space()
	if sp != _sight_space:
		_sight_space = sp
		_sight.set_space(sp)


func sees_structure(eye: Vector3, st: Entity) -> bool:
	var r := ray(eye, st.position + Vector3(0, 1.0, 0))
	if r.is_empty():
		return true
	var e := ent_of(r.collider)
	return e == st


# --- shooting ------------------------------------------------------------------------

## `zone`: above nothing it's a player's own shot, its way and what it meets
## already traced (CommanderBody.fire_sight): it goes to `aim`, no dice, and
## strikes `zone` times as hard (more in the head, Gunplay.HEAD).
func fire_bullet(shooter: Entity, muzzle: Vector3, aim: Vector3, tgt: Entity, w: Dictionary, accm := 1.0, zone := 0.0) -> void:
	var dist := muzzle.distance_to(aim)
	var hit := false
	var cart := Ballistics.of(w)
	var aimed := zone > 0.0
	if aimed:
		# laid by a player's own hand, its way already traced (CommanderBody.fire_sight):
		# no dice, it goes exactly there
		hit = tgt != null
	elif tgt:
		var p: float = float(w.acc) * accm
		p *= clampf(1.25 - dist / float(w.range), 0.1, 1.0)
		if not w.get("aa", false):
			# set his sights or held over for a range he guessed: far enough
			# out, the round falls short of a man or sails over him (a flak
			# gun's radar ranges its mark for it)
			p *= Ballistics.drop_k(cart, dist, _tall(tgt), Ballistics.RANGE_ERR_SIGHT if shooter is Vehicle or w.has("aim") else Ballistics.RANGE_ERR_EYE)
		p *= tgt.hit_factor()
		if shooter is Soldier:
			p *= 1.0 - (shooter as Soldier).suppression * 0.0065
		if world.rules.has_upgrade(shooter.team, "optics"):
			p *= 1.15
		if tgt is Soldier:
			p *= world.terrain.hit_mul(tgt.position, muzzle, (tgt as Soldier).posture == Soldier.Post.PRONE)
			# a man in a trench is only really exposed to fire from along his bay
			# (enfilade); from the front the parapet takes most of it
			if world.in_trench(tgt.position) and not TrenchSpots.trench_enfiladed(world, tgt.position, muzzle):
				p *= 0.45
		if Paradrop.flying(tgt) and not w.get("aa", false):
			p *= 0.4
		if tgt is Drone:
			p = (0.08 if String(w.snd) == "hmg" else (0.045 if String(w.snd) == "mg" else 0.03)) * clampf(1.3 - dist / 40.0, 0.3, 1.0)
		hit = world.rng.randf() < p
		if hit and smoke_blocks(muzzle, aim):
			hit = false
	var dir := (aim - muzzle).normalized()
	var end := aim
	if not hit and not aimed:
		var side := dir.cross(Vector3.UP).normalized()
		var mr := world.rng.randf_range(0.5, 2.0) * (0.6 + dist / 60.0)
		end = aim + side * world.rng.randf_range(-1.0, 1.0) * mr + Vector3.UP * world.rng.randf_range(-0.5, 0.9) * mr * 0.6
		# it flies on past the mark (some way past a far one), dropping away
		# under the line it was sent along
		var on := minf(dist * 1.5 + 6.0, maxf(float(w.range) * 1.4, dist * 1.1 + 20.0))
		end = Ballistics.past(cart, muzzle, end, on)
	var r := ray(muzzle, end, shooter.get_exclude())
	var impact := 0
	var soft_tgt := tgt is Soldier or tgt is Drone
	var dmg_k := 1.0
	var spent := 1.0  # what the air has taken out of it by the time it gets there
	if not r.is_empty():
		var hp: Vector3 = r.position
		var ent := ent_of(r.collider)
		spent = Ballistics.dmg_k(cart, muzzle.distance_to(hp))
		# what's in the way may not stop it: a hedge, a car door, a plaster wall
		var through := false
		var in_way := muzzle.distance_to(hp) < dist - 0.35
		if ent is Structure and (soft_tgt or tgt == null) and (in_way or not hit):
			var m := Cover.mat_of(ent)
			if world.rng.randf() < Cover.PASS[m][Cover.pen_class(w)]:
				through = true
				dmg_k = Cover.PASS_DMG[m]
				(ent as Structure).take_damage(float(w.dmg) * 0.05, shooter)
				if world.settings.get("debug", false):
					world.stat("t%d_pen" % shooter.team)
				if not hit:
					_through_hits(shooter, hp, end, w, dmg_k * spent)
		if hit and soft_tgt and in_way and not through:
			hit = false
		if through and hit:
			pass  # it carries on into the man behind it
		elif not hit or not soft_tgt:
			end = hp
			impact = Fx.HIT_DIRT
			hit = false
			if ent is Vehicle:
				impact = (ent as Vehicle).bullet_hit(hp, dir, w, shooter, spent)
			elif ent is Structure:
				var st := ent as Structure
				st.take_damage(float(w.dmg) * 0.05, shooter)
				impact = Fx.surface_of(st, hp)
	if end.y < 0.0:
		var t := muzzle.y / maxf(0.001, muzzle.y - end.y)
		end = muzzle.lerp(end, t)
		if impact == 0:
			impact = 1
	if hit:
		if tgt is Soldier:
			var dmg := float(w.dmg) * world.rng.randf_range(0.8, 1.2) * dmg_k * Ballistics.dmg_k(cart, dist)
			if aimed:
				dmg = float(w.dmg) * zone * dmg_k * Ballistics.dmg_k(cart, dist)
			elif world.rng.randf() < 0.08:
				dmg *= 2.5
			(tgt as Soldier).shot_in_head = zone > 1.0
			(tgt as Soldier).take_damage(dmg, shooter, dir, "bullet")
			impact = 2
			if w.has("aim") and shooter is Soldier:
				(shooter as Soldier).sniped(tgt as Soldier)
		elif tgt is Drone:
			(tgt as Drone).shot_down()
			impact = 3
		elif Paradrop.is_plane(tgt):
			# a transport on its drop run: flak guns are made for it, anything else barely marks it
			(tgt as Projectile).aircraft_hit(float(w.dmg) * (2.0 if w.get("aa", false) else (0.45 if w.get("ap", false) else 0.05)), shooter)
			impact = 3
		elif tgt is Projectile:
			# cannon shells into a support aircraft overhead (AirDefence)
			if (tgt as Projectile).air_hit(float(w.dmg), shooter):
				world.stat("aa_gun_kill")
	world.battle.shot(shooter, hit)
	if world.settings.get("debug", false):
		world.stat("t%d_shots" % shooter.team)
		if tgt:
			world.stat("t%d_aimed" % shooter.team)
		if hit:
			world.stat("t%d_hits" % shooter.team)
		if not r.is_empty() and tgt is Soldier and not hit:
			world.stat("t%d_blocked" % shooter.team)
	if w.has("he") and (impact != 0 or hit or end.y < world.ground_y(end) + 0.2):
		var hep: Vector3 = tgt.center_point() if hit and tgt and not (tgt is Drone) else end
		if w.get("airburst", false) and tgt is Soldier and world.terrain.in_trench(tgt.position) and Defs.flat(end - tgt.position).length() < 3.0:
			# programmed airburst: the round bursts right over the trench
			hep = Vector3(tgt.position.x, world.terrain.landform.height(tgt.position) + 1.4, tgt.position.z) + Vector3(world.rng.randf_range(-0.8, 0.8), 0, world.rng.randf_range(-0.8, 0.8))
		# (the burst is seen when the grenade the eye follows out gets there)
		var seen := GunFx.flight_time(String(w.get("look", w.snd)), muzzle.distance_to(end))
		explode(hep, {"dmg": float(w.dmg) * 1.6, "radius": float(w.he), "fling": 4.0, "at": 0.0, "src": shooter, "team": shooter.team, "size": 0.38, "struct_mult": 1.5, "veh_mult": 0.1, "seen_after": seen, "vfx": "ac"})
	_suppress(muzzle, end, shooter.team, float(w.supp), tgt if hit else null, float(w.get("supp_r", SUPP_R)))
	var now := world.time
	if now > float(_reveal.get(shooter.eid, 0.0)):
		_reveal[shooter.eid] = now + 1.5
		# (a sniper's single crack echoes off everything: only men near him can
		# tell where it came from; telling a squad twice changes nothing, so each is told once)
		Squad.report_to(world.enemy_squads_near(shooter.position, float(w.get("reveal", 75.0)), shooter.team), shooter)
	world.fx_event([Fx.SHOT, muzzle, end, impact, String(w.snd), shooter.eid])


## How tall a mark is to a round coming in level: a man by how he holds
## himself, a vehicle by its hull, an aircraft by its spread.
func _tall(e: Entity) -> float:
	if e is Soldier:
		match (e as Soldier).posture:
			Soldier.Post.PRONE:
				return 0.45
			Soldier.Post.CROUCH:
				return 1.1
		return 1.7
	return 2.4 if e is Vehicle else 8.0


## A round that went through soft cover can still find someone sheltering
## behind it (a burst into a hedge, through a car, a wall a machine gun is
## chewing up).
func _through_hits(shooter: Entity, hp: Vector3, end: Vector3, w: Dictionary, dmg_k: float) -> void:
	var dir := (end - hp).normalized()
	var far := hp + dir * 3.0
	for s in world.soldiers_near((hp + far) * 0.5, 2.0):
		if s.team == shooter.team or s.life != Soldier.Life.ALIVE:
			continue
		if Defs.dist_point_segment(s.center_point(), hp, far) > 0.45:
			continue
		if world.rng.randf() < 0.35:
			s.take_damage(float(w.dmg) * dmg_k * world.rng.randf_range(0.8, 1.2), shooter, dir, "bullet")
			world.stat("through_hit")
		return


## Every man a round cracks past within `r` of its line takes some of its
## `amount` of suppression, the more the nearer it went by.
func _suppress(a: Vector3, b: Vector3, team: int, amount: float, hit_tgt: Entity, r := SUPP_R) -> void:
	if world.grid:
		# The grid gives each man followed by his distance from the shot.
		# Apply the effects here, in order, as each can draw on the battle's dice.
		var misses: Array = world.grid.near_misses(a, b, r, team)
		for i: int in range(0, misses.size(), 2):
			var man: Soldier = misses[i]
			if man != hit_tgt and man.team != team and man.life == Soldier.Life.ALIVE:
				man.add_suppression(amount * (1.0 - float(misses[i + 1]) / r), a)
		return
	# (a man within r of the line is within r of it on the ground too)
	for s: Soldier in world.soldiers_near_line(a, b, r):
		if s.team == team or s.life != Soldier.Life.ALIVE or s == hit_tgt:
			continue
		var d := Defs.dist_point_segment(s.position + Vector3(0, 1.0, 0), a, b)
		if d < r:
			s.add_suppression(amount * (1.0 - d / r), a)


func melee_hit(a: Soldier, b: Variant) -> void:
	if b == null or not (b is Soldier) or b.gone or b.life != Soldier.Life.ALIVE:
		return
	if Defs.flat(b.position - a.position).length() > 2.4:
		return
	b.take_damage(world.rng.randf_range(45.0, 75.0), a, (b.position - a.position).normalized(), "melee")
	b.suppression = minf(100.0, b.suppression + 40.0)
	world.fx_event([Fx.MELEE, b.position + Vector3(0, 1.2, 0)])


func throw_grenade(s: Soldier, pos: Vector3, kind: String, fuse := 3.4) -> Projectile:
	var from := s.position + Vector3(0, 1.7, 0) + Defs.dir_of(s.rotation.y) * 0.3
	return world.spawn("projectile", {"ptype": kind, "team": s.team, "pos": from, "vel": ballistic_vel(from, pos), "thrower": s.eid, "fuse": fuse if kind == "frag" else 1.0})


## A short, flat throw from the shoulder: in through a doorway or a window,
## under the lintel, rather than lobbed high over a wall.
func throw_grenade_low(s: Soldier, pos: Vector3, fuse := 3.4) -> Projectile:
	var from := s.position + Vector3(0, 1.45, 0) + Defs.dir_of(s.rotation.y) * 0.35
	var t := clampf(Defs.flat(pos - from).length() / 11.0, 0.3, 0.75)
	var v := (pos - from) / t + Vector3(0, 0.5 * Projectile.GRAVITY * t, 0)
	return world.spawn("projectile", {"ptype": ProjectileKind.FRAG, "team": s.team, "pos": from, "vel": v, "thrower": s.eid, "fuse": fuse})


func ballistic_vel(from: Vector3, to: Vector3) -> Vector3:
	var dist := Defs.flat(to - from).length()
	var t := clampf(dist / 14.0, 0.6, 1.7)
	return (to - from) / t + Vector3(0, 0.5 * Projectile.GRAVITY * t, 0)


func fire_rocket(s: Soldier, t: Entity) -> void:
	var from := s.eye_pos() + Defs.dir_of(s.rotation.y) * 0.7 + Vector3(0, 0.1, 0)
	var aim := t.center_point()
	var dist := from.distance_to(aim)
	if t is Vehicle:
		aim += (t as Vehicle).velocity * (dist / 60.0)
	aim += Vector3(world.rng.randf_range(-1, 1), world.rng.randf_range(-0.5, 0.5), world.rng.randf_range(-1, 1)) * dist * 0.025
	var dir := (aim - from).normalized()
	world.spawn("projectile", {"ptype": ProjectileKind.ROCKET, "team": s.team, "pos": from, "vel": dir * 60.0, "thrower": s.eid})
	world.fx_event([Fx.LAUNCH, from, dir, s.eid])


## Mortar round: aimed by the firing table (FireMission), it comes down on a
## high arc after the charge's time of flight, off by the gun's aiming error
## for this mission and its dispersion round to round. `fm`: the fire
## mission it belongs to ([id, first, last] from its queue; empty for a round
## the crew fire on their own).
func fire_mortar(src: Soldier, from: Vector3, tgt: Vector3, kind: String, gun := "mortar", fm: Array = []) -> void:
	var d := Defs.flat(tgt - from).length()
	var along := Defs.flat(tgt - from)
	var err := FireMission.errors(gun, d)
	var bias := lay(src.eid, from, tgt, gun, int(fm[0]) if fm.size() > 0 else 0)
	var tp := FireMission.fall(world.rng, tgt, along, Vector2(err.x, err.y), bias)
	tp.y = 0.05
	var flight := FireMission.time_of_flight(gun, d)
	if kind == "illum":
		tp = world.flares.burst_point(tp)  # (a star shell bursts high over the spot)
		flight += 2.0
	var first := fm.size() > 1 and bool(fm[1])
	world.spawn("projectile", {"ptype": {"smoke": "mortar_smoke", "illum": "mortar_illum"}.get(kind, "mortar"), "team": src.team, "pos": from,
		"origin": from, "target": tp, "T": flight, "thrower": src.eid, "aim": Vector3(tgt.x, 0.0, tgt.z), "splash": first})
	world.fx_event([Fx.MORTAR, from])
	world.stat("mortar_round")
	if first:
		src.say("Shot, over!", true)
		world.send_msg(src.team, "info", "Mortars: shot, over. Time of flight %d." % int(roundf(flight)), tgt)
	if fm.size() > 2 and bool(fm[2]):
		src.say("Rounds complete!", true)
		world.stat("fm_complete")


var _missions := 0
var _lays: Dictionary = {}  # gun (its eid) -> [where, when, aiming error, mission] of its last lay


## A number for a new fire mission: every round of it shares one lay.
func next_mission() -> int:
	_missions += 1
	return _missions


## The aiming error gun `key` fires mission `mission` with at `at`: the one it
## laid this mission with, or a new lay (smaller on ground it has just fired
## on: FireMission.mission_bias). Mission 0: a round the crew fire on their own.
func lay(key: int, from: Vector3, at: Vector3, gun: String, mission: int) -> Vector3:
	var last: Array = _lays.get(key, [])
	if mission != 0 and last.size() == 4 and int(last[3]) == mission:
		return last[2]
	var err := FireMission.errors(gun, Defs.flat(at - from).length())
	var prev: Array = [last[0], last[1], last[2]] if last.size() == 4 else []
	var bias := FireMission.mission_bias(world.rng, prev, at, world.time, err.z, Defs.flat(at - from))
	_lays[key] = [at, world.time, bias, mission]
	return bias


## AT post: guided missile (Coalition) or recoilless round (Rebels).
func fire_at(src: Soldier, from: Vector3, t: Entity, guided: bool) -> void:
	var aim := t.center_point()
	var dist := from.distance_to(aim)
	if guided:
		var dir := ((aim - from).normalized() + Vector3(0, 0.3, 0)).normalized()
		world.spawn("projectile", {"ptype": ProjectileKind.ATGM, "team": src.team, "pos": from, "vel": dir * 26.0, "thrower": src.eid, "tgt": t.eid, "target": aim})
		world.fx_event([Fx.LAUNCH, from, dir])
	else:
		if t is Vehicle:
			aim += (t as Vehicle).velocity * (dist / 90.0)
		aim += Vector3(world.rng.randf_range(-1, 1), world.rng.randf_range(-0.3, 0.3), world.rng.randf_range(-1, 1)) * dist * 0.012
		var dir2 := (aim - from).normalized()
		world.spawn("projectile", {"ptype": ProjectileKind.RECOILLESS, "team": src.team, "pos": from, "vel": dir2 * 90.0, "thrower": src.eid})
		world.fx_event([Fx.LAUNCH, from, dir2])
	world.stat("at_launch")


func launch_drone(s: Soldier, t: Entity) -> Drone:
	var d: Drone = world.spawn("drone", {"team": s.team, "pos": s.position + Vector3(0, 1.0, 0) + Defs.dir_of(s.rotation.y) * 0.8, "operator": s.eid, "target": t.eid})
	d.operator = s
	d.target = t
	if world.rules.has_upgrade(s.team, "warheads"):
		d.warhead = 1.5
	return d


## Use battle time so pausing or stepping a match also pauses the shell.
func queue_cannon(origin: Vector3, contact: Vector3, shooter: Vehicle, normal: Vector3, blast: Dictionary) -> void:
	_cannon_rounds.append({"due": world.time + Fx.cannon_flight(origin, contact), "pos": contact,
		"eid": shooter.eid, "credit": world.battle._who(shooter), "normal": normal, "blast": blast})


func land_cannon_rounds() -> void:
	var i := 0
	while i < _cannon_rounds.size():
		var shell: Dictionary = _cannon_rounds[i]
		if world.time < float(shell.due):
			i += 1
			continue
		_cannon_rounds.remove_at(i)
		var blast: Dictionary = shell.blast
		blast["src"] = world.entity(shell.eid)
		if shell.normal != Vector3.ZERO:
			blast["hull_normal"] = shell.normal
		var previous := world.battle.blame_hit(shell.credit)
		_explode(shell.pos, blast)
		world.battle.end_blame(previous)


## d keys: dmg, radius, fling, at (anti-armour), src, team, size, track, dir, top,
## by (who called it in, when no src fired it: fire support, a mine), seen_after
## (seconds before the burst is shown: a round still in flight to the eye)
func explode(pos: Vector3, d: Dictionary) -> void:
	var was: Array = world.battle.blame(int(d.get("by", 0)), int(d.get("team", -1))) if d.get("src") == null else []
	_explode(pos, d)
	if d.get("src") == null:
		world.battle.end_blame(was)


func _explode(pos: Vector3, d: Dictionary) -> void:
	if d.has("hull_normal"):
		# Contact comes first, including when this hit replaces a tank with its wreck.
		world.fx_event([Fx.EXPLODE, pos, float(d.get("size", 1.0)), String(d.get("vfx", "he")), true, d.hull_normal])
	var dmg: float = d.get("dmg", 120.0)
	var r: float = d.get("radius", 5.0)
	if d.get("top", false) and r >= 3.5:
		world.note_heavy_impact(pos)
	var fling: float = d.get("fling", 8.0)
	var src: Variant = d.get("src")
	var fr := r * 2.4
	var blast_in_trench := world.terrain.in_trench(pos)
	for s in world.soldiers_near(pos, fr):
		if s.life == Soldier.Life.HIDDEN:
			continue
		var c: Vector3 = s.center_point()
		var dist := pos.distance_to(c)
		if dist < r:
			var rb := ray(pos + Vector3(0, 0.35, 0), c)
			var blocked := not rb.is_empty()
			var bk := 0.25
			if blocked and ent_of(rb.collider) is Structure:
				bk = Cover.BLAST[Cover.mat_of(ent_of(rb.collider))]
			# dug in: only a round that lands in the trench itself really hurts
			var sheltered: bool = world.terrain.in_trench(s.position) and not (blast_in_trench and dist < r * 0.6)
			if sheltered:
				blocked = true
			var f := pow(1.0 - dist / r, 1.2)
			var dd := dmg * f * ((0.25 if sheltered else bk) if blocked else 1.0) * (0.5 if sheltered else 1.0) * world.terrain.blast_mul(s.position)
			if OS.has_environment("FL_DEBUG_BLAST") and world.terrain.in_trench(s.position):
				print("BLAST on %s dist=%.1f pos=%s blast_in_trench=%s blocked=%s sheltered=%s dd=%.0f hp=%.0f" % [s.sname, dist, str(pos.snapped(Vector3.ONE * 0.1)), str(blast_in_trench), str(blocked), str(sheltered), dd, s.hp])
			if s.posture == Soldier.Post.PRONE and s.life == Soldier.Life.ALIVE:
				# lying flat lets the fragments fly over him, but not a round
				# that bursts on him: the shelter comes in over the first metre and a half
				dd *= lerpf(1.0, 0.55, clampf(dist / 1.5, 0.0, 1.0))
			if dd > 3.0:
				s.take_damage(dd, src, (c - pos).normalized(), "explosion")
			if not blocked and dist < r * 0.8 and fling > 0.0:
				s.fling_from(pos, fling * (1.0 - dist / (r * 0.8)) + 2.0)
		if dist < fr:
			s.flinch_from(pos, dist, fr)
	for v in world.vehicles_near(pos, r + 4.0):
		v.explosion_hit(pos, d)
	for st: Variant in world.structures_near(pos, r + 1.0):
		if st.gone:
			continue
		# (a bridge is long and narrow: how far the burst was from it, not its middle)
		var sd: float = st.box_dist(pos) if st.skind == StructureKind.BRIDGE else Defs.flat(st.position - pos).length() - st.radius * 0.5
		if sd < r:
			var f2 := clampf(1.0 - sd / r, 0.2, 1.0)
			var mult := 1.0
			if st.skind in [StructureKind.WIRE, StructureKind.MINES]:
				mult = 6.0
			st.hit_from = pos
			# (a round made to breach - a rocket, a shell - can hole masonry;
			# a hand grenade only scars it)
			st.hole_from = pos if float(d.get("struct_mult", 1.0)) >= 1.5 else Vector3.INF
			st.take_damage(dmg * f2 * mult * float(d.get("struct_mult", 1.0)), src)
	for dr: Variant in world.drones.duplicate():
		if dr.position.distance_to(pos) < r and not dr.dead:
			dr.shot_down()
	# heavy blasts throw cars and crates across the ground
	var bsize := float(d.get("size", 1.0))
	if bsize >= 1.6:
		for st: Variant in world.structures_near(pos, r + 6.0):
			if not st.gone and st.skind in [StructureKind.CAR, StructureKind.CRATES]:
				st.toss_from(pos, bsize)
	# the flash and the burning fragments may set what's close alight
	world.fires.blast(pos, bsize, r)
	if not d.has("hull_normal"):
		var later: float = d.get("seen_after", 0.0)
		world.fx_event([Fx.EXPLODE, pos, bsize, String(d.get("vfx", "he"))] if later <= 0.0 else [Fx.EXPLODE, pos, bsize, String(d.get("vfx", "he")), false, Vector3.ZERO, later])
		world.terrain.add_crater(pos, bsize)


# --- cover ----------------------------------------------------------------------------

## The best place within `radius` of `anchor` for s to fight from against the
## threats: a fighting position on something solid (see Cover) - preferring
## what stops the most, where he can shoot back, close by and not taken - or
## a fold in the ground (a crater, a rubble heap, the woods).
func find_cover(s: Soldier, anchor: Vector3, radius: float, threats: Array, prone: bool) -> Dictionary:
	# Without an approach to shelter from, no candidate can pass the protection
	# test. Keep his existing quiet-sector behaviour without surveying the town.
	if threats.is_empty():
		return {}
	# Men can use cover near their assigned place without vaulting away from the squad.
	var grouped := s.squad != null and not s.detached and not prone
	# a tripod gun goes down on something: a wall, sandbags, a trench's
	# parapet, a crater's lip - he'll carry it a few metres off his place for one
	var gun := s.cur_weapon().has("deploy")
	if grouped:
		radius = clampf(radius, 3.0, MG_COVER_R) if gun else minf(radius, 3.0)
	var cands := []
	var r2 := radius * radius
	for st in StructureSearch.near(world, anchor, radius + 4.0):
		if not st.provides_cover() or st.burn > 0.0:
			continue  # (nobody gets down behind something that's on fire)
		for i: Variant in st.anc_p.size():
			var p: Vector3 = st.anc_p[i]
			var d2 := Defs.flat(p - anchor).length_squared()
			if d2 <= r2 and not world.fires.hot_at(p):
				cands.append([d2 + Defs.flat(p - s.position).length_squared() * 0.3, st, i])
	# ground cover too: craters, rubble heaps, woods
	var tm: TerrainMap = world.terrain
	var ri := int(radius)
	var ac := tm.idx_of(anchor)
	var ax := ac % TerrainMap.N
	var az := ac / TerrainMap.N
	if not threats.is_empty():
		for z in range(maxi(0, az - ri), mini(TerrainMap.N, az + ri + 1), 2):
			for x in range(maxi(0, ax - ri), mini(TerrainMap.N, ax + ri + 1), 2):
				var i := z * TerrainMap.N + x
				if tm.cov[i] < 2 or tm.solid[i] > 0 or tm.trench[i] > 0:
					continue
				if tm.crater[i] == 0 and tm.rubble[i] == 0 and tm.woods[i] == 0 and tm.riprap[i] == 0:
					continue  # cells beside walls: the wall's own positions are better
				var p2 := tm.center(i)
				var d3 := Defs.flat(p2 - anchor).length_squared()
				if d3 <= r2 and world.nav.walkable(p2) and not world.fires.hot_at(p2):
					cands.append([d3 + Defs.flat(p2 - s.position).length_squared() * 0.3 + 4.0, null, p2])
	if cands.is_empty():
		return {}
	cands.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
	var best := {}
	var best_s := -1e9
	var w := s.cur_weapon()
	var rng_w: float = float(w.get("range", 50.0)) if not w.is_empty() else 50.0
	var unarmed := w.is_empty() or s.is_bearer()
	var evals := 0
	for c: Variant in cands:
		if evals >= 20:
			break
		var ev: Dictionary
		var st: Variant = c[1]
		var candidate: Vector3 = st.anc_p[c[2]] if st != null else c[2]
		if grouped and not world.terrain.group_spot(candidate, anchor, radius, st.anc_n[c[2]] if st != null else Vector3.ZERO):
			continue
		if st != null:
			var ai: int = c[2]
			if not Cover.reachable(world, st.anc_p[ai]):
				continue
			evals += 1
			ev = Cover.evaluate(world, st, ai, threats, prone) if not threats.is_empty() else {}
			if ev.is_empty():
				continue
		else:
			var p2: Vector3 = c[2]
			var ti := tm.idx_of(p2)
			# a crater's lip, a heap of rubble, the boulders of a bank or the
			# trees: lie or kneel in it
			var gh := 0.45 if tm.crater[ti] > 0 else (0.75 if tm.rubble[ti] > 0 else (0.4 if tm.riprap[ti] > 0 else 0.0))
			var tdir := Defs.flat(threats[0] - p2).normalized()
			ev = {"type": Soldier.Cov.LOW, "prot": 0.45 if gh == 0.0 else 0.7, "fire": true, "lean": Vector3.ZERO,
				"tdir": tdir, "pos": p2, "n": tdir if gh > 0.0 else Vector3.ZERO,
				"h": gh, "mat": Cover.SOFT if gh == 0.0 else Cover.HARD, "st": null, "ai": -1}
		var p: Vector3 = ev.pos
		var sc: float = float(ev.prot) * 10.0 + [0.0, 1.8, 3.4, 4.2][int(ev.mat)]
		if st != null and st.anc_k[int(ev.ai)] == Cover.STACK:
			sc -= 2.5  # Keep the front row preferred when it has room.
		match int(ev.type):
			Soldier.Cov.LOW:
				sc += 1.0 if prone else (4.0 if ev.fire else 1.5)
			Soldier.Cov.LEAN:
				sc += 3.5
			Soldier.Cov.HIDE:
				sc += 4.0 if (prone or unarmed) else 0.0
		if gun:
			# the gun has to sit on the cover and fire over it: a low wall or a
			# parapet is everything; a corner or a hiding place is no use to it
			if int(ev.type) == Soldier.Cov.LOW and ev.fire:
				sc += 5.0 if float(ev.h) > 0.0 else 2.0
			elif int(ev.type) != Soldier.Cov.LOW:
				sc -= 6.0
		if prone and float(ev.h) > 0.0 and Cover.stance(float(ev.h)) == Cover.PRONE:
			sc += 1.5  # crawling: a low lip is just the thing
		sc -= Defs.flat(p - anchor).length() * 0.35
		sc -= Defs.flat(p - s.position).length() * 0.12
		if st != null and st == s.cover_st and int(ev.ai) == s.cover_ai:
			sc += 2.5  # where he already is: no shuffling about
		if not prone and not threats.is_empty() and Defs.flat(threats[0] - p).length() > rng_w:
			sc -= 3.0
		if _claimed(p, s):
			continue  # An occupied firing position cannot fit a second body.
		if world.ground_y(p) < -0.1:
			sc += 6.0  # inside a dug trench: far better than lying behind anything
		if sc > best_s:
			best_s = sc
			best = ev
	if world.settings.get("debug_cover", false):
		print("COVER %s anchor=%s threats=%d cands=%d best=%s mat=%s h=%s" % [s.sname, str(anchor.round()), threats.size(), cands.size(),
			str(best.get("type", -1)), str(best.get("mat", -1)), str(best.get("h", -1))])
	if best.is_empty() or float(best.prot) <= 0.0:
		return {}
	return best


## Share of the threats (enemy eye points) a spot is hidden from, at height h.
func prot_at(p: Vector3, threats: Array, h: float) -> float:
	if threats.is_empty():
		return 0.0
	var g := world.ground_y(p)
	var n := 0
	for th: Variant in threats:
		var stop := ray_stop(p + Vector3(0, g + h, 0), th)
		if stop != Vector3.INF and p.distance_to(stop) < 3.5:
			n += 1
	return float(n) / threats.size()


## Is that spot someone else's - a man standing on it, or one already on
## his way there (his squad mates are checked wherever they are)?
func _claimed(p: Vector3, s: Soldier) -> bool:
	if s.squad:
		for o in s.squad.members:
			if o != s and o.life == Soldier.Life.ALIVE and Defs.flat(o.cover_pos - p).length() < 1.0 and (o.at_cover or o.goal_kind == MoveGoal.COVER):
				return true
	for o in world.soldiers_near(p, 1.3):
		if o == s or o.team != s.team or o.life != Soldier.Life.ALIVE:
			continue
		if Defs.flat(o.cover_pos - p).length() < 1.0 or Defs.flat(o.position - p).length() < 0.8:
			return true
	return false
