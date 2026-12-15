extends UnitTest
## The men's part of the spatial hash and the sight search comes from their
## rows in SoldierBody's table (SoldierBody.grid_rows), which their setters
## keep as their fields change. It must give exactly what the pass over them
## in script gave (World._grid_soldier_rows): the same men in the same order,
## where they stand to the last bit, their sides, and the same contacts with
## the same factors.


func test_the_mens_rows_are_what_the_script_pass_gave() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var lives := [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD, Soldier.Life.SURRENDER, Soldier.Life.HIDDEN]
	for i in 800:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.body.eid = man.eid  # (as World._register does)
		man.team = [0, 0, 1, 1, -1][rng.randi_range(0, 4)]
		man.life = lives[rng.randi_range(0, lives.size() - 1)]
		man.posture = rng.randi_range(0, 4)
		man.at_cover = rng.randf() < 0.4
		man.last_shot_t = [-99.0, 5.0, 18.5, 19.0, 19.9, 11.95, 12.0, 12.05][rng.randi_range(0, 7)]
		if rng.randf() < 0.3:
			man.path = PackedVector3Array([Vector3.ZERO, Vector3.ONE])
			man.path_i = rng.randi_range(0, 2)
		man._path_pending = rng.randf() < 0.1
		man.position = Vector3(rng.randf_range(-300.0, 300.0), rng.randf_range(-2.0, 30.0), rng.randf_range(-300.0, 300.0))
		world.soldiers.append(man)
	world.time = 20.0
	# (some change after they were made, as in a battle)
	for k in 200:
		var man: Soldier = world.soldiers[rng.randi_range(0, world.soldiers.size() - 1)]
		match k % 5:
			0: man.team = 1 - maxi(man.team, 0)
			1: man.life = Soldier.Life.DOWNED
			2: man.posture = Soldier.Post.PRONE
			3: man.at_cover = not man.at_cover
			4: man.last_shot_t = world.time - 1.0
	var rows := PackedInt32Array()
	for s: Soldier in world.soldiers:
		rows.append(s.body.slot())
	var want := world._grid_soldier_rows()
	var got := SoldierBody.grid_rows(rows, world.soldiers, world.time)
	eq(got.size(), 6, "men, where they stand, sides, soldier marks, contacts and their figures")
	eq((got[0] as Array).size(), (want[0] as Array).size(), "as many men")
	var same_men := true
	for k in (want[0] as Array).size():
		if got[0][k] != want[0][k]:
			same_men = false
	check(same_men, "the same men in the same order")
	eq(got[1], want[1], "where they stand, to the last bit")
	eq(got[2], want[2], "their sides")
	eq(got[3], want[3], "each marked a soldier")
	eq(got[4], want[4], "the same contacts")
	eq(got[5], want[5], "with the same factors")
	# (the mix had every case in it)
	var hidden := 0
	var still := 0
	for s: Soldier in world.soldiers:
		if s.life == Soldier.Life.HIDDEN:
			hidden += 1
	for k in range(2, (want[5] as PackedFloat64Array).size(), 3):
		if want[5][k] < 1.0:
			still += 1
	check(hidden > 50, "some hidden: %d" % hidden)
	check(still > 20, "some lying still in cover: %d" % still)
	check((want[4] as PackedInt32Array).size() / 3 > 200, "plenty of contacts")
