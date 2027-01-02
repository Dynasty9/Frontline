extends UnitTest
## A man a building has gone up round (stood inside its walls, where no step
## takes him anywhere) asks for his route across the map once, not every
## tick: each fresh route ended at the same blocked first step, and two such
## men at a base had the map searched for them several times a second all
## battle, 5 to 15 ms each time. Once the wall comes down he sets off.

func test_a_walled_in_man_asks_for_his_route_once_until_the_ground_changes() -> void:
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
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.profile_paths = true  # (counts the routes searched for)
	# three walls side by side, a metre and a half thick, with him in the middle one
	var walls: Array[Structure] = []
	for k in 3:
		var wall := Structure.new()
		wall.world = w
		wall.eid = 10 + k
		wall.skind = "tall_wall"
		wall.size = Vector3(10, 2.6, 0.5)
		wall.position = Vector3(0, 0, (k - 1) * 0.5)
		wall._define_parts()
		w.entities[wall.eid] = wall
		w.nav.add_structure(wall)
		walls.append(wall)
	w.nav.finalize()
	var spot := Vector3(0.3, 0, 0.05)
	assert(w.nav.kind_at(spot) == Nav.SOLID and not w.nav._foot_clear(spot), "He stands inside the wall")

	var man := Soldier.new()
	man.world = w
	man.eid = 20
	man.hp = 100.0
	man.position = spot
	w.add_child(man)
	var goal := Vector3(0.3, 0, 20.0)
	man.go_to(goal, "slot", 1)
	var before := w.nav.path_calls
	for i in 300:
		w.nav.process_paths()
		man._move_tick(1.0 / 30.0, 3.0)
	assert(Defs.flat(man.position - spot).length() < 0.01, "He can't move (got to %s)" % man.position)
	assert(w.nav.path_calls - before <= 2, "and asked for his route %d times in 10 s, not every tick" % (w.nav.path_calls - before))

	for wall: Structure in walls:
		w.nav.remove_structure(wall)
	for i in 600:
		w.nav.process_paths()
		man._move_tick(1.0 / 30.0, 3.0)
	assert(Defs.flat(man.position - goal).length() < 1.0, "With the wall gone he walks off to where he was sent (got to %s)" % man.position)
	for wall: Structure in walls:
		wall.free()
	w.free()


## The danger moves on about once a second while there's fighting anywhere,
## and it's the ground that walls him in, so for the danger alone he asks
## again only every Soldier.WALLED_IN_DANGER_WAIT s, not every second.
func test_a_walled_in_man_asks_again_seldom_as_the_danger_moves_on() -> void:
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
	w.settings = {"seed": 3}
	w.terrain = TerrainMap.new(w)
	w.water = WaterMap.new(w)
	w.nav = Nav.new()
	w.nav.terrain = w.terrain
	w.nav.profile_paths = true  # (counts the routes searched for)
	var wall := Structure.new()
	wall.world = w
	wall.eid = 10
	wall.skind = "tall_wall"
	wall.size = Vector3(10, 2.6, 1.5)
	wall.position = Vector3.ZERO
	wall._define_parts()
	w.entities[wall.eid] = wall
	w.nav.add_structure(wall)
	w.nav.finalize()
	var spot := Vector3(0.3, 0, 0.05)
	assert(w.nav.kind_at(spot) == Nav.SOLID and not w.nav._foot_clear(spot), "He stands inside the wall")

	var man := Soldier.new()
	man.world = w
	man.eid = 20
	man.team = 0
	man.hp = 100.0
	man.position = spot
	w.add_child(man)
	man.go_to(Vector3(0.3, 0, 20.0), "slot", 1)
	var before := w.nav.path_calls
	# 30 s, his side's picture of the danger moving on every second
	for i in 900:
		if i % 30 == 29:
			w.nav.hnav_i.danger_revision[0] += 1
		w.time += 1.0 / 30.0
		w.nav.process_paths()
		man._move_tick(1.0 / 30.0, 3.0)
	assert(Defs.flat(man.position - spot).length() < 0.01, "He can't move (got to %s)" % man.position)
	var asked := w.nav.path_calls - before
	assert(asked >= 2 and asked <= 5, "and asked for his route %d times in 30 s, not every second" % asked)
	wall.free()
	w.free()
