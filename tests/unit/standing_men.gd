extends UnitTest
## A man at a halt takes only the steps of his fight tick that can change
## something for him: no walking step with no route to walk, no look for water
## under his feet where the same tick found him on dry ground. What he does is
## what he did when he asked every time.

const STEP := World.SIMULATION_STEP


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
	w.rng.seed = 4
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.recompute_all()
	w.time = 100.0
	return w


func _man(w: World, at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = 1
	s.team = 0
	s.hp = 100.0
	s.max_hp = 100.0
	s.position = at
	s.hold_pos = at
	w.add_child(s)
	s.body.think_t = 100.0  # (not due to think)
	return s


## The walking step says "not moving" to a man with no route, and leaves him
## as he was: what his fight tick takes for granted.
func test_with_no_route_there_is_no_step_to_take() -> void:
	var w := _world()
	var man := _man(w, Vector3(3.5, 0, 4.5))
	man._stuck_t = 1.0
	for native: bool in [true, false]:
		Soldier.native_walk = native
		eq(man._move_tick_work(STEP, man._speed()), false, "he isn't moving")
		eq(man.position, Vector3(3.5, 0, 4.5), "he stands where he stood")
		eq(man._stuck_t, 1.0, "nor is he any nearer to being stuck")
	Soldier.native_walk = true
	w.free()


## His beat of hesitation runs down though his route was called off, and
## while a route is on its way he counts as on the move.
func test_hesitating_or_waiting_for_a_route_still_takes_the_step() -> void:
	var w := _world()
	var man := _man(w, Vector3(3.5, 0, 4.5))
	man._hesit_t = STEP * 1.5
	man._fight_tick_work(STEP)
	check(is_equal_approx(man._hesit_t, STEP * 0.5), "a tick off his hesitation")
	man._fight_tick_work(STEP)
	check(man._hesit_t <= 0.0, "and the rest of it")
	man._path_pending = true
	man._fight_tick_work(STEP)
	eq(int(w.stats.get("path_wait", 0)), 1, "he waits for his route")
	man._path_pending = false
	man.path = PackedVector3Array([Vector3(3.5, 0, 4.5), Vector3(9.5, 0, 4.5)])
	man.path_i = 1
	man._fight_tick_work(STEP)
	check(man.position.x > 3.5, "and sets off along it")
	w.free()


## A kneeling man whose tick takes him off dry ground into the water gets up
## in that same tick; on dry ground he stays down.
func test_he_gets_up_in_water_he_steps_into() -> void:
	var w := _world()
	w.terrain.dh.fill(-0.6)
	var dry := Vector3(3.5, 0, 4.5)
	var wet := Vector3(6.5, 0, 4.5)
	w.terrain.base[w.terrain.idx_of(wet)] = TerrainMap.SHALLOW
	check(w.water.depth_at(wet) > 0.15, "the water is deep enough to matter")
	var man := _man(w, dry)
	man.suppression = 10.0  # (a round or two cracking past: down on a knee, and on every tick)
	man._supp_t = w.time
	man._alive(STEP)
	eq(man.posture, Soldier.Post.CROUCH, "on dry ground he kneels")
	man.position = wet
	man._weapon_tick_work(STEP, false, Soldier.FireMode.NORMAL)
	eq(man.posture, Soldier.Post.STAND, "in the water he's on his feet the same tick")
	man._alive(STEP)
	eq(man.posture, Soldier.Post.STAND, "and stays on them")
	man.position = dry
	man._alive(STEP)
	eq(man.posture, Soldier.Post.CROUCH, "back on dry ground he kneels again")
	w.free()
