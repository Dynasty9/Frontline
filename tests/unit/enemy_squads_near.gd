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
