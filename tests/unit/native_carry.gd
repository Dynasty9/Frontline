extends UnitTest
## How a man carries himself (his posture, whether he could fire from it) and
## what he's doing come from his body (SoldierBody.carry and own) for most men
## on most ticks, and from the script (Soldier._weapon_tick_work,
## _choose_act_work) for the rest. Both must answer the same: men in every
## state a fight leaves them in have the same fight tick, one twin each way,
## and end it the same to the last bit, the battle's dice included.

const MEN := 3000
const DT := 1.0 / 30.0

var _wall_at := Vector3(6, 0, 6)
var _rounds := 0


## Counts the rounds a man fires, and lets none of them fly. Whatever anyone
## looks at is in sight every other second.
class NoRounds extends Combat:
	var fired := 0
	func can_see_from(_eye: Vector3, _e: Entity, _ex: Array) -> bool:
		return fmod(world.time, 2.0) < 1.0
	func fire_bullet(_shooter: Entity, _muzzle: Vector3, _at: Vector3, _tgt: Entity, _w: Dictionary, _accm := 1.0, _zone := 0.0) -> void:
		fired += 1


## A man who counts the ticks his script runs from the top, and from his weapon.
class Counted extends Soldier:
	var whole := 0
	var rest := 0
	func sim_after_upkeep(dt: float, bits: int) -> void:
		whole += 1
		super(dt, bits)
	func sim_from_weapon(dt: float, moving: bool) -> void:
		rest += 1
		super(dt, moving)
	func sim_from_walk(dt: float) -> void:
		rest += 1
		super(dt)
	## (all a look round changes here is whether others stand too close)
	func _think() -> void:
		_sep = Vector3(world.rng.randf_range(-0.6, 0.6), 0, 0.2) if world.rng.randf() < 0.4 else Vector3.ZERO


func _world() -> World:
	MapDims.N = 64
	MapDims.HALF = 32.0
	MapDims.SIZE = 64.0
	TerrainMap.N = 64
	TerrainMap.H = 32.0
	TerrainMap.DN = 128
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var w := World.new()
	w.srv = true
	w.has_view = false
	w.settings = {"seed": 3}
	w.rules = Rules.new(w)
	w.terrain = TerrainMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.recompute_all()
	w.combat = NoRounds.new(w)
	w.time = 100.0
	return w


## A squad in contact or out of it, its morale and how much covering fire it owes.
func _squad(w: World, rng: RandomNumberGenerator) -> Squad:
	var q := Squad.new()
	q.world = w
	q.sid = 1
	q.morale = rng.randf_range(5.0, 100.0)
	if rng.randf() < 0.4:
		q.heard.append([Vector3(20, 0, 0), w.time - rng.randf_range(0.0, 12.0)])
	if rng.randf() < 0.4:
		q.cover_fire_until = w.time + 5.0
		q.cover_fire_pos = Vector3(0, 0, 30)
	return q


## A man in some state or other, all of it drawn from `rng`.
func _man(w: World, q: Squad, rng: RandomNumberGenerator, seen: Entity, s := Soldier.new()) -> Soldier:
	s.world = w
	s.srv = true
	s.eid = 1 + rng.randi() % 40
	s.body.eid = s.eid  # (as World._register tells it)
	s.team = rng.randi() % 2
	s.utype = "rifleman" if rng.randf() < 0.7 else "mg_gunner"
	s.udef = Defs.UNITS[s.utype]
	s.wdef = Defs.WEAPONS[s.udef.weapon]
	s.hp = 100.0
	s.max_hp = 100.0
	s.mag = rng.randi_range(0, 30)
	s.reserve = rng.randi_range(0, 90)
	s.drive = rng.randf_range(-1.0, 1.0)
	s.position = Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10))
	if rng.randf() < 0.3:
		s.position = _wall_at + Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2))
	s.rotation.y = rng.randf_range(-PI, PI)
	s._stuck_p = s.position
	if q != null and rng.randf() < 0.8:
		s.squad = q
	s.body.suppression = [0.0, 3.0, 6.0, 15.0, 25.0, 40.0, 66.0, 90.0, 100.0][rng.randi() % 9]
	s.posture = rng.randi() % 3 as Soldier.Post
	s.act = [Soldier.Act.IDLE, Soldier.Act.WALK, Soldier.Act.RUN, Soldier.Act.CRAWL, Soldier.Act.SHOOT][rng.randi() % 5]
	s.move_mode = rng.randi() % 3
	s.stamina = rng.randf()
	s.at_cover = rng.randf() < 0.6
	s.cover_type = rng.randi() % 4
	s.cover_h = [0.0, 0.0, 0.5, 0.9, 1.4][rng.randi() % 5]
	s.cover_pos = s.position
	if rng.randf() < 0.5:
		s.cover_n = Vector3.FORWARD
	s.peek_up = rng.randf() < 0.3
	s.blind = rng.randf() < 0.1
	s.peek_t = rng.randf_range(-0.1, 2.0)
	s._shifting = rng.randf() < 0.15
	s.stance = Soldier.Stance.AUTO if rng.randf() < 0.85 else rng.randi() % 4
	if rng.randf() < 0.8:
		s._sector = Vector3.RIGHT
	if rng.randf() < 0.3:
		s.vis_targets = [seen]
	s.body.hit_dirt_t = 0.6 if rng.randf() < 0.1 else 0.0
	s.last_shot_t = w.time - [0.1, 0.34, 0.36, 1.0, 60.0][rng.randi() % 5]
	s.reload_t = rng.randf_range(0.0, 2.0) if rng.randf() < 0.15 else 0.0
	s.fire_t = rng.randf_range(-0.4, 0.2)
	s.door_kick = rng.randf() < 0.5
	s._prone_retry = rng.randf_range(0.0, 0.5) if rng.randf() < 0.3 else 0.0
	s.next_cover_eval = w.time + rng.randf_range(-1.0, 1.0)
	if rng.randf() < 0.1:
		s._prone_settle = 0.3
	if rng.randf() < 0.5:
		# on his way somewhere
		s.path = PackedVector3Array([s.position, s.position + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(3, 5))])
		s.path_i = 1
		s.goal = s.path[1]
		s.goal_kind = MoveGoal.COVER if rng.randf() < 0.25 else MoveGoal.SLOT
		if rng.randf() < 0.1:
			s.door_wait = 0.5
		if rng.randf() < 0.1:
			s.body.hesit_t = 0.4
		if rng.randf() < 0.1:
			s.slide_t = 0.3
		if rng.randf() < 0.4:
			s.set_pace(rng.randf_range(0.7, 1.3))
	if rng.randf() < 0.3:
		s._sep = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
	return s


func _left_as(s: Soldier, w: World) -> Array:
	return [(w.combat as NoRounds).fired, s.posture, s.act, s.peek_up, s.blind, s.peek_t, s.fire_t, s.reload_t, s.position, s.rotation, s._prone_retry,
			s._prone_settle, s._prone_back_goal, s._watching, s._stayed, s.mag, s.calm_t, s.stamina, w.rng.state]


## Where two men's ticks first part, and each one's state there.
func _parting(a: Array, b: Array) -> String:
	for k in a.size():
		if a[k] != b[k]:
			return "state %d, native %s, script %s" % [k, a[k], b[k]]
	return "nowhere"


func _wall() -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = Defs.L_COVER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.0, 0.4)
	shape.shape = box
	wall.add_child(shape)
	wall.position = _wall_at + Vector3(0, 0.5, 0)
	add_child(wall)
	return wall


func test_the_body_and_the_script_carry_every_man_the_same() -> void:
	var wall := _wall()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w := _world()
	var seen := Entity.new()
	seen.gone = true  # (in view, and nothing he could fire at)
	var postures := {}
	var acts := {}
	var carried := 0
	var left_to_body := 0
	var off := 0
	for i in MEN:
		var ends: Array = []
		for native: bool in [true, false]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 90000 + i
			w.rng.seed = i
			(w.combat as NoRounds).fired = 0
			w.time = 100.0 + (i % 50) * 0.1
			var s := _man(w, _squad(w, rng), rng, seen)
			add_child(s)
			s.set_process(false)
			Soldier.native_carry = native
			w.bind_ground()
			var states: Array = []
			for tick in 3:
				s._push_own()
				s._fight_tick_work(DT)
				states.append(s.posture)
				if native and s._act_due != 0:
					left_to_body += 1
				s._posture_sanity(DT)
				states.append(_left_as(s, w))
				states.append(s._shuffle)
				w.time += DT
			if native:
				var sup := s.body.suppression
				var pinned := sup > Soldier.PINS_NOBODY and sup >= (s.squad.pin_at() if s.squad else 60.0) + 8.0 * s.drive
				if s.body.carry(s.is_moving(), pinned, s._shifting, s._sector != Vector3.ZERO, true, false, w.time) >= 0:
					carried += 1
			ends.append(states)
			_rounds += (w.combat as NoRounds).fired
			postures[s.posture] = int(postures.get(s.posture, 0)) + 1
			acts[s.act] = int(acts.get(s.act, 0)) + 1
			w.ground_view.release()
			SoldierBody.walk_on(null)
			s.squad = null
			s.free()
		Soldier.native_carry = true
		if ends[0] != ends[1]:
			off += 1
			if off <= 3:
				_fail("man %d: %s" % [i, _parting(ends[0], ends[1])])
	eq(off, 0, "men the two ways carried differently")
	check(carried > MEN / 3, "his body answered for most (%d of %d)" % [carried, MEN])
	check(left_to_body > MEN, "and worked out what they were doing (%d)" % left_to_body)
	check(_rounds > 300, "and some of them fired (%d rounds)" % _rounds)
	for post: int in [Soldier.Post.STAND, Soldier.Post.CROUCH, Soldier.Post.PRONE]:
		check(int(postures.get(post, 0)) > 100, "men ended in posture %d" % post)
	for a: int in [Soldier.Act.IDLE, Soldier.Act.WALK, Soldier.Act.RUN, Soldier.Act.SHOOT, Soldier.Act.RELOAD, Soldier.Act.KICK]:
		check(int(acts.get(a, 0)) > 20, "men ended doing %d" % a)
	seen.free()
	wall.free()
	w.free()


## What may happen to a man between two of his ticks, `rng` picking it.
func _something_happens(s: Soldier, rng: RandomNumberGenerator, seen: Entity, foe: Soldier) -> void:
	match rng.randi() % 75:
		0:
			s.stance = rng.randi() % 4
		1, 2:
			s.body.suppression = rng.randf_range(0.0, 100.0)
			s._supp_t = s.world.time
		3:
			s.vis_targets = [seen]
		4:
			s.vis_targets = []
		5:
			s.target = seen if rng.randf() < 0.5 else null
		6:
			s._start_reload()
		7:
			s.peek_t = minf(s.peek_t, 0.2)
		8, 30, 31, 32:
			s.cover_pos = s.position + Vector3(rng.randf_range(0.0, 0.5), 0, 0)
			s.cover_type = rng.randi() % 4
		9:
			s.position.x += 0.1
		10:
			s.cf_until = s.world.time + 0.3
		11:
			s.body.hit_dirt_t = 0.3
		12:
			s.act = Soldier.Act.HEAL
		13:
			s.base_y = rng.randf_range(0.0, 0.3)
		14:
			if s.squad:
				s.squad.morale = rng.randf_range(5.0, 100.0)
		15:
			s.at_cover = not s.at_cover
		16:
			s.idle_act = Soldier.Act.IDLE_CHAT
		17:
			s.last_shot_t = s.world.time
		18, 19:
			s.target = foe
		20:
			foe.life = Soldier.Life.DEAD
		21:
			s.roe = rng.randi() % 3 as Soldier.Roe
		22, 23, 24, 25:
			s.body.think_t = 0.001  # (a look round: Counted, and he had just stepped aside)
			s._shuffle = true
		26:
			s.set_pace(rng.randf_range(0.7, 1.3))
		27:
			s.move_mode = rng.randi() % 3
		28:
			if s.is_moving():
				s.path = PackedVector3Array()
				s.path_i = 0
		29:
			s.body.hesit_t = 0.2


func test_a_man_standing_his_ground_ticks_the_same_in_one_visit() -> void:
	await _in_one_visit(false)


func test_a_man_on_the_move_ticks_the_same_in_one_visit() -> void:
	await _in_one_visit(true)


func _in_one_visit(marching: bool) -> void:
	var wall := _wall()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := wall.get_world_3d().direct_space_state
	var w := _world()
	var seen := Entity.new()
	seen.gone = true
	var foe := Soldier.new()
	foe.world = w
	foe.position = Vector3(0, 0, 25)
	var ticks := 0
	var script_ticks := 0
	var rests := 0
	var off := 0
	for i in MEN / 2:
		var ends: Array = []
		for native: bool in [true, false]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 70000 + i
			w.rng.seed = i
			(w.combat as NoRounds).fired = 0
			w.time = 100.0 + (i % 50) * 0.1
			var s: Counted = _man(w, _squad(w, rng), rng, seen, Counted.new())
			foe.life = Soldier.Life.ALIVE
			if rng.randf() < 0.4:
				s.target = foe
			if marching:
				# (a corner or two, then the end of it within the ticks for some)
				var way := PackedVector3Array([s.position])
				for leg in 3:
					way.append(way[-1] + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(0.2, 1.5)))
				s.path = way
				s.path_i = 1
				s.goal = way[-1]
				s.goal_kind = MoveGoal.COVER if rng.randf() < 0.1 else MoveGoal.SLOT
			else:
				s.path = PackedVector3Array()
				s.path_i = 0
				s.goal_kind = ""
				if rng.randf() < 0.4:
					# up over his barrier for a while, with someone to fire at
					s.at_cover = true
					s.cover_type = Soldier.Cov.LOW
					s.cover_h = 0.9
					s.peek_up = true
					s.blind = false
					s.reload_t = 0.0
					s.fire_t = rng.randf_range(0.1, 0.6)
					s._peek_from = w.time - rng.randf_range(0.0, 2.0)
					s._up_supp = rng.randf_range(0.0, 20.0)
					s.target = foe
					s.roe = [Soldier.Roe.FREE, Soldier.Roe.FREE, Soldier.Roe.RETURN, Soldier.Roe.HOLD][rng.randi() % 4]
			s.door_wait = 0.0
			s.stance = Soldier.Stance.AUTO
			s._sector = Vector3.RIGHT
			s._watching = s.peek_up and s.target == null and rng.randf() < 0.5
			s._supp_t = w.time - rng.randf_range(0.0, 8.0)
			if rng.randf() < 0.6:
				s.body.suppression = rng.randf_range(0.0, 40.0)
			s.stamina = rng.randf_range(0.2, 0.6)
			s.position.y = [0.0, 0.0, 0.2, -0.1][rng.randi() % 4]
			s.body.think_t = 50.0
			s.body.doing_t = 0.05  # (what players are shown he's doing: every eighth tick)
			add_child(s)
			s.set_process(false)
			var men: Array[Soldier] = [s]
			w.bind_ground()
			var states: Array = []
			for tick in 12:
				Soldier.native_carry = native
				if not native:
					s.body.standing = false
					s.body.set_label(-1)
				SoldierBody.upkeep_all(PackedInt32Array([s.body.slot()]), DT, w.time)
				w._men_in_turn(men, DT, space)
				states.append([s.motion_velocity, s.body.posture, s.body.act, s.body.fire_t, s.body.peek_t, s.body.reload_t, s.body.quiet_dt,
						s.body.at_cover, s.body.peek_up, s.body.cover_type, s.body.prone_check_t, s.doing, s.doing_ent])
				states.append(_left_as(s, w))
				w.time += DT
				_something_happens(s, rng, seen, foe)
			ends.append(states)
			if native:
				ticks += 12
				script_ticks += s.whole
				rests += s.rest
			w.ground_view.release()
			SoldierBody.walk_on(null)
			s.squad = null
			s.free()
		Soldier.native_carry = true
		if ends[0] != ends[1]:
			off += 1
			if off <= 3:
				_fail("man %d: %s" % [i, _parting(ends[0], ends[1])])
	eq(off, 0, "men the two ways left differently")
	check(script_ticks < ticks * 2 / 3, "most ticks ran in the body (%d of %d were the script's)" % [script_ticks, ticks])
	check(rests > MEN / 10, "and some handed on to the script at his weapon (%d)" % rests)
	seen.free()
	foe.free()
	wall.free()
	w.free()


func test_the_dead_lie_the_same_without_their_script() -> void:
	var w := _world()
	var whole := 0
	for i in 200:
		var ends: Array = []
		for native: bool in [true, false]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 50000 + i
			w.rng.seed = i
			w.time = 100.0
			var s: Counted = _man(w, null, rng, null, Counted.new())
			s.path = PackedVector3Array()
			s.path_i = 0
			s.goal_kind = ""
			s.life = Soldier.Life.DEAD
			s.dead_t = w.time
			s.position.y = rng.randf_range(-0.2, 0.6) if rng.randf() < 0.2 else 0.0
			s.body.doing_t = 500.0
			add_child(s)
			s.set_process(false)
			var men: Array[Soldier] = [s]
			w.bind_ground()
			var states: Array = []
			for tick in 160:
				Soldier.native_carry = native
				if not native:
					s.body.standing = false
					s.body.set_label(-1)
				SoldierBody.upkeep_all(PackedInt32Array([s.body.slot()]), DT, w.time)
				w._men_in_turn(men, DT, get_viewport().find_world_3d().direct_space_state)
				states.append([s.position, s.act, s.posture, s.motion_velocity, w.rng.state])
				w.time += DT
				if tick > 20:
					match rng.randi() % 200:
						0:
							s.position.y += 0.2
						1:
							s.act = Soldier.Act.CARRIED
						2:
							s.carried_by = [s]  # (a dead man carries nobody: put down again at once)
			ends.append(states)
			if native:
				whole += s.whole
			w.ground_view.release()
			SoldierBody.walk_on(null)
			s.free()
		Soldier.native_carry = true
		if ends[0] != ends[1]:
			_fail("dead man %d: %s" % [i, _parting(ends[0], ends[1])])
			break
	check(whole < 200 * 160 * 3 / 4, "the settled ones lay without it (%d of %d ticks were the script's)" % [whole, 200 * 160])
	w.free()


func test_a_man_with_nothing_on_would_have_found_nothing() -> void:
	var w := _world()
	var quiet := 0
	var held_back := 0
	for i in 4000:
		var rng := RandomNumberGenerator.new()
		rng.seed = 30000 + i
		w.rng.seed = i
		var s := _man(w, _squad(w, rng), rng, null)
		s.reserve = 90 + rng.randi() % 200
		s.frags = rng.randi() % 2
		s.rockets = rng.randi() % 2
		s.manpads = int(rng.randf() < 0.1)
		s.mortar_rounds = int(rng.randf() < 0.1)
		s.drones_left = int(rng.randf() < 0.1)
		for cd: String in ["bt_next_breach", "grenade_cd", "rocket_cd", "manpads_cd", "mortar_cd", "drone_cd", "scav_t"]:
			s.set(cd, w.time + rng.randf_range(-1.0, 4.0))
		s.melee_cd = w.time + 1.0
		# (a grenade ready in the hand of a man who can't throw it now - holding
		# his fire, pinned, his squad in ambush - is nothing on either)
		s.roe = rng.randi() % 3
		s.suppression = rng.randf_range(0.0, 100.0)
		var ambush := rng.randf() < 0.2
		if s.squad != null:
			s.squad.ambush = ambush
		var dice: int = w.rng.state
		if s.nothing_on():
			quiet += 1
			if s.frags > 0 and w.time >= s.grenade_cd:
				held_back += 1
			var was := [s.bt_next_breach, s.grenade_cd, s.rocket_cd, s.manpads_cd, s.mortar_cd, s.drone_cd, s.scav_t]
			SoldierBrain.scavenge(s)
			var found := SoldierBrain.busy(s) or SoldierBrain.grenade_close(s) or SoldierBrain.can_breach(s) or s._try_mortar() \
					or SoldierSpecialWeapons.try_melee(s) or SoldierSpecialWeapons.try_manpads(s) or SoldierSpecialWeapons.try_rocket(s) \
					or SoldierSpecialWeapons.try_drone(s) or SoldierSpecialWeapons.try_grenade(s)
			if found or was != [s.bt_next_breach, s.grenade_cd, s.rocket_cd, s.manpads_cd, s.mortar_cd, s.drone_cd, s.scav_t] or dice != w.rng.state:
				_fail("man %d had something on" % i)
				break
		s.squad = null
		s.free()
	check(quiet > 400, "and there were enough of them (%d)" % quiet)
	check(held_back > 50, "some of them with a grenade ready that they couldn't throw (%d)" % held_back)
	w.free()
