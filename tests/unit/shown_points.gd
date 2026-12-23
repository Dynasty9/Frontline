extends UnitTest
## What shows of a man to someone looking at him is worked out from his
## native row (SoldierBody.shown), which the script keeps up to date as it
## writes his life, posture, cover and lean: it must give what
## Soldier.exposed_points gives, point for point, in every state he can be in.


func test_his_row_shows_what_he_shows() -> void:
	var nest := Structure.new()
	nest.skind = "mg_nest"
	var post := Structure.new()
	post.skind = "mortar_pit"
	var man := Soldier.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var lives := [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD]
	var heights := [0.0, 0.3, 0.62, 0.8, 1.11, 1.12, 1.4]
	var differs := 0
	for i in 600:
		man.position = Vector3(rng.randf_range(-50, 50), rng.randf_range(-2, 8), rng.randf_range(-50, 50))
		man.life = lives[rng.randi() % lives.size()]
		man.posture = rng.randi() % 5
		man.at_cover = rng.randf() < 0.6
		man.cover_type = rng.randi() % 3
		man.cover_h = heights[rng.randi() % heights.size()]
		man.cover_n = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		man.lean_dir = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		man.peek_up = rng.randf() < 0.5
		man.blind = rng.randf() < 0.3
		var r := rng.randf()
		man.mounted = nest if r < 0.2 else (post if r < 0.3 else null)
		var want := PackedVector3Array(man.exposed_points())
		var got: PackedVector3Array = man.body.shown()
		if got != want:
			differs += 1
		eq(got, want, "state %d" % i)
	eq(differs, 0, "every state should show the same points")
	man.mounted = null
	man.free()
	nest.free()
	post.free()
