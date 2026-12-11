extends UnitTest
## Village dogs and cats (Pet): fed enough by one man it follows him, it runs
## from shooting, it lies down by him if he's killed, and a player's own man
## crouched still beside it feeds it too.


func _world() -> World:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var world := World.new()
	world.has_view = false
	world.nav = Nav.new()
	world.rules = Rules.new(world)
	world.rng.seed = 4
	return world


func _man(world: World, eid: int, at: Vector3) -> Soldier:
	var s := Soldier.new()
	s.world = world
	s.eid = eid
	s.team = 0
	s.hp = 100.0
	s.position = at
	s.sname = "Man%d" % eid
	s.pers = Personality.pack(Personality.FARM, 0.1, 0.0, 0.6, 0.1)
	s._unpack_pers()
	s.last_shot_t = -100.0
	world.add_child(s)
	world._hadd(s)
	world.entities[eid] = s
	return s


func _pet(world: World, species: int, at: Vector3) -> Pet:
	var p := Pet.new()
	p.world = world
	p.srv = true
	p.eid = Pet.EID0 + species
	p.species = species
	p.position = at
	p.home = at
	world.add_child(p)
	world.entities[p.eid] = p
	world.pets.append(p)
	p.on_spawned()
	return p


func test_fed_enough_by_one_man_it_follows_him() -> void:
	var world := _world()
	var s := _man(world, 1, Vector3.ZERO)
	var dog := _pet(world, Pet.DOG, Vector3(1.5, 0, 0))
	dog.fed_by(s)
	eq(dog.friend_id, -1, "one meal isn't enough")
	dog.fed_by(s)
	eq(dog.friend_id, -1, "nor two")
	dog.fed_by(s)
	eq(dog.friend_id, s.eid, "three and it's his")
	eq(int(world.stats.get("pet_adopted", 0)), 1, "told")
	dog._st_t = 0.0
	s.position = Vector3(10, 0, 0)
	dog._think()
	eq(dog.st, Pet.ST_FOLLOW, "it goes after him")
	check(Defs.flat(dog._goal - s.position).length() < 2.5, "to his heels")
	var cat := _pet(world, Pet.CAT, Vector3(0, 0, 3))
	for i in 3:
		cat.fed_by(s)
	eq(cat.friend_id, -1, "a cat takes longer")
	cat.fed_by(s)
	eq(cat.friend_id, s.eid, "but comes round")
	world.free()


func test_it_runs_from_shooting_and_mourns_its_man() -> void:
	var world := _world()
	var s := _man(world, 1, Vector3.ZERO)
	var shooter := _man(world, 2, Vector3(8, 0, 0))
	var dog := _pet(world, Pet.DOG, Vector3(5, 0, 0))
	shooter.last_shot_t = world.time
	dog._think()
	eq(dog.st, Pet.ST_FLEE, "a shot nearby: it runs")
	check(dog._goal.x < dog.position.x, "away from it")
	shooter.last_shot_t = -100.0
	dog._st_t = 0.0
	for i in 3:
		dog.fed_by(s)
	dog._st_t = 0.0
	s.life = Soldier.Life.DEAD
	dog._think()
	eq(dog.st, Pet.ST_MOURN, "its man dead: it goes and lies by him")
	eq(int(world.stats.get("pet_mourns", 0)), 1, "counted")
	world.free()


func test_a_player_crouched_beside_it_feeds_it() -> void:
	var world := _world()
	var s := _man(world, 1, Vector3.ZERO)
	s.ctl_peer = 5
	s.posture = Soldier.Post.CROUCH
	var cat := _pet(world, Pet.CAT, Vector3(1.0, 0, 0))
	for i in 4:
		cat._think()
	eq(int(world.stats.get("pet_fed_by_player", 0)), 1, "two seconds crouched still beside it")
	check(float(cat.fond.get(s.eid, 0.0)) > 0.0, "it likes him a little")
	world.free()


func test_a_soldier_with_a_heart_feeds_the_dog_at_his_feet() -> void:
	var world := _world()
	var s := _man(world, 1, Vector3.ZERO)
	var dog := _pet(world, Pet.DOG, Vector3(1.0, 0, 0))
	var fed := false
	for i in 20:
		if SoldierDowntime.maybe_feed(s, dog):
			fed = true
			break
	check(fed, "he gives it something")
	eq(s.task, "feed", "down on his heels")
	for i in 60:
		if s.task == "":
			break
		SoldierDowntime.feed_tick(s, 0.1)
	eq(s.task, "", "done")
	check(float(dog.fond.get(s.eid, 0.0)) > 0.0, "it likes him")
	world.free()
