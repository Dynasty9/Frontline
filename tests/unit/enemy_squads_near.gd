extends UnitTest
## A shot gives the firer away to every enemy squad with a living man within
## 75 m of him. World.enemy_squads_near finds those squads in one look over
## the cells, each once: it must give exactly the squads, in the order of their
## first man, that going through soldiers_near and checking each man did.


func test_the_squads_of_living_enemies_in_reach_each_once_in_order() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var squads: Array[Squad] = []
	for i in 30:
		var squad := Squad.new()
		squad.world = world
		squads.append(squad)
	for i in 500:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.team = [0, 0, 1, 1, -1][rng.randi_range(0, 4)]
		man.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD][rng.randi_range(0, 4)]
		if rng.randf() < 0.85:
			man.squad = squads[rng.randi_range(0, squads.size() - 1)]
		man.position = Vector3(rng.randf_range(-160.0, 160.0), 0.0, rng.randf_range(-160.0, 160.0))
		world.soldiers.append(man)
	world._rebuild_uhash()
	var told := 0
	for k in 60:
		var at := Vector3(rng.randf_range(-150.0, 150.0), 0.0, rng.randf_range(-150.0, 150.0))
		var team := k % 2
		var r := 75.0 if k % 3 else rng.randf_range(1.0, 40.0)
		# (as Combat.fire_bullet went about it before)
		var before: Array[Squad] = []
		for s in world.soldiers_near(at, r):
			if s.team != team and s.team >= 0 and s.squad and s.life == Soldier.Life.ALIVE and not before.has(s.squad):
				before.append(s.squad)
		# (compared by their place in the list: a failure prints a few numbers)
		var got: Array[int] = []
		for q: Squad in world.enemy_squads_near(at, r, team):
			got.append(squads.find(q))
		var want: Array[int] = []
		for q: Squad in before:
			want.append(squads.find(q))
		eq(got, want, "the squads %s m round %s for side %d" % [r, at, team])
		told += before.size()
	check(told > 100, "squads told of shots: %d" % told)


## Within a tick men walk, fall, change squads and are taken off the field after
## the index was made, and each must count as he is now: a squad whose first man
## has moved out of reach is still found by its next.
func test_men_who_moved_fell_or_left_since_the_index_was_made() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var squads: Array[Squad] = []
	for i in 24:
		var squad := Squad.new()
		squad.world = world
		squads.append(squad)
	for i in 400:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		man.team = i % 2
		man.life = Soldier.Life.ALIVE
		man.squad = squads[(i / 2) % 12 * 2 + man.team]
		man.position = Vector3(rng.randf_range(-110.0, 110.0), 0.0, rng.randf_range(-110.0, 110.0))
		world.soldiers.append(man)
	world._rebuild_uhash()
	var told := 0
	var left_out := 0  # squads near, but with nobody in reach
	for k in 80:
		for j in 6:
			var man: Soldier = world.soldiers[rng.randi_range(0, world.soldiers.size() - 1)]
			match j:
				0, 1, 2:
					man.position += Vector3(rng.randf_range(-30.0, 30.0), 0.0, rng.randf_range(-30.0, 30.0))
				3:
					man.life = Soldier.Life.DOWNED if man.life == Soldier.Life.ALIVE else Soldier.Life.ALIVE
				4:
					man.squad = squads[rng.randi_range(0, 11) * 2 + man.team]
				5:
					man.squad = null
		var at := Vector3(rng.randf_range(-90.0, 90.0), 0.0, rng.randf_range(-90.0, 90.0))
		var team := k % 2
		var r := 75.0 if k % 2 else rng.randf_range(5.0, 40.0)
		var want: Array[int] = []
		for s in world.soldiers_near(at, r):
			if s.team != team and s.squad and s.life == Soldier.Life.ALIVE and not want.has(squads.find(s.squad)):
				want.append(squads.find(s.squad))
		# (and those a little farther off, which mustn't come in)
		var about: Array[int] = []
		for s in world.soldiers_near(at, r + 60.0):
			if s.team != team and s.squad and s.life == Soldier.Life.ALIVE and not about.has(squads.find(s.squad)):
				about.append(squads.find(s.squad))
		left_out += about.size() - want.size()
		var got: Array[int] = []
		for q: Squad in world.enemy_squads_near(at, r, team):
			got.append(squads.find(q))
		eq(got, want, "the squads %s m round %s for side %d" % [r, at, team])
		told += want.size()
	check(told > 100, "squads told of shots: %d" % told)
	check(left_out > 20, "squads with nobody in reach left out: %d" % left_out)
