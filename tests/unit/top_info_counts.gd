extends UnitTest
## The observer's balance of forces counts each side's living men from their
## rows in one native call (SoldierBody.alive_by_side): the counts must be the
## ones the script made going over every man, whatever his side and his state,
## and follow a man who falls or changes side.


func _script_counts(world: World) -> Array[int]:
	var n: Array[int] = [0, 0]
	for s: Soldier in world.soldiers:
		if s.life == Soldier.Life.ALIVE and s.team >= 0 and s.team < 2:
			n[s.team] += 1
	return n


func test_the_sides_living_men_are_counted_as_the_script_counted_them() -> void:
	MapDims.configure(1024)
	var world := World.new()
	world.local_team = -1
	world.team_info = [{}, {}]
	var bar := HudTopInfo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lives: Array[int] = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD,
		Soldier.Life.SURRENDER, Soldier.Life.CAPTIVE, Soldier.Life.HIDDEN]
	for i: int in 300:
		var s := Soldier.new()
		s.team = rng.randi_range(-1, 2)
		s.life = lives[rng.randi() % lives.size()]
		world.soldiers.append(s)
	var want := _script_counts(world)
	var got: Array = bar._gather(world)
	check(int(got[2]) == want[0] and int(got[3]) == want[1],
		"Each side's living men as the script counted them (%d and %d, want %d and %d)" % [int(got[2]), int(got[3]), want[0], want[1]])
	# (men fall, and change side, after they were made)
	for i: int in 60:
		var s: Soldier = world.soldiers[rng.randi() % world.soldiers.size()]
		if rng.randf() < 0.5:
			s.life = lives[rng.randi() % lives.size()]
		else:
			s.team = rng.randi_range(-1, 2)
	want = _script_counts(world)
	got = bar._gather(world)
	check(int(got[2]) == want[0] and int(got[3]) == want[1],
		"The counts follow men who fall or change side (%d and %d, want %d and %d)" % [int(got[2]), int(got[3]), want[0], want[1]])
	check(want[0] > 0 and want[1] > 0, "Both sides have living men to count")
	for s: Soldier in world.soldiers:
		s.free()
	world.soldiers.clear()
	bar.free()
	world.free()
