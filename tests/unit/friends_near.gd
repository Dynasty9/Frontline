extends UnitTest
## A squad's morale counts the friends about it (SquadBrain._friends_near)
## from its own team's squads only, and passes over a squad whose centre is
## already known to be too far off, or past the three that count, without
## looking at its men. That must not change what morale sees: no friends, or
## how many up to three, the same as checking every squad in the world (the
## way it was written before). And it must work out the same squads' centres
## as before, since the first one worked out in a tick is kept for the rest
## of it.


## _friends_near as it was before: every squad in the world checked in turn.
func _as_before(q: Squad, r: float) -> int:
	var c := q.centroid()
	var n := 0
	for o: Variant in q.world.squads.values():
		if o == q or o.team != q.team or o.drill == SquadDrill.ROUT or not o.has_alive_members():
			continue
		if Defs.flat(o.centroid() - c).length() < r:
			n += 1
	for v in q.world.vehicles_near(c, r):
		if v.team == q.team and not v.gone and int(v.vdef.get("armor", 0)) >= 1:
			n += 1
	return n


func _squad(world: World, rng: RandomNumberGenerator, team: int, straight := false) -> Squad:
	var sq: Squad
	if straight:  # put straight into the list, as a test might, not through new_squad
		sq = Squad.new()
		sq.world = world
		sq.team = team
		sq.sid = 100000 + world.squads.size() + rng.randi_range(0, 99999) * 100
		world.squads[sq.sid] = sq
	else:
		sq = world.new_squad(team, 0, "rifle")
	var at := Vector3(rng.randf_range(-90.0, 90.0), 0.0, rng.randf_range(-90.0, 90.0))
	for i in rng.randi_range(0, 6):
		var man := Soldier.new()
		man.world = world
		man.team = team
		man.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD][rng.randi_range(0, 3)]
		man.gone = rng.randf() < 0.1
		man.position = at + Vector3(rng.randf_range(-6.0, 6.0), 0.0, rng.randf_range(-6.0, 6.0))
		man.squad = sq
		sq.members.append(man)
	if rng.randf() < 0.2:
		sq.drill = SquadDrill.ROUT
	return sq


## Which squads have their centre worked out for this tick.
func _centres_known(world: World) -> Array:
	var out := []
	for sq: Squad in world.squads.values():
		if sq._centroid_t == world.time:
			out.append(sq.sid)
	return out


func test_the_same_friends_and_centres_as_checking_every_squad() -> void:
	var world := World.new()
	world.time = 50.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var counts := {0: 0, 1: 0, 2: 0, 3: 0}
	for trial in 60:
		world.time += 0.5
		for i in rng.randi_range(0, 4 if trial < 20 else 1):
			_squad(world, rng, rng.randi_range(0, 2))
		# now and then a squad goes, or one is put straight into the list
		if rng.randf() < 0.3 and not world.squads.is_empty():
			world.remove_squad(world.squads.values()[rng.randi_range(0, world.squads.size() - 1)])
		if rng.randf() < 0.3:
			_squad(world, rng, rng.randi_range(0, 2), true)
		if world.squads.is_empty():
			continue
		# some centres already worked out this tick, some not
		for sq: Squad in world.squads.values():
			if rng.randf() < 0.5:
				sq.centroid()
		var known := _centres_known(world)
		var q: Squad = world.squads.values()[rng.randi_range(0, world.squads.size() - 1)]
		var r: float = [20.0, 45.0, 80.0][rng.randi_range(0, 2)]
		var before := _as_before(q, r)
		var worked_out := _centres_known(world)
		for sq: Squad in world.squads.values():
			if not known.has(sq.sid):
				sq._centroid_t = -1.0
		var now := SquadBrain._friends_near(q, r)
		eq(now == 0, before == 0, "no friends, or some (trial %d)" % trial)
		eq(mini(now, 3), mini(before, 3), "friends up to three (trial %d)" % trial)
		eq(_centres_known(world), worked_out, "the same centres worked out (trial %d)" % trial)
		counts[mini(before, 3)] += 1
	# (the trials see no friends, a few and more than three)
	check(counts[0] > 0 and counts[3] > 0, "a spread of answers: %s" % counts)


func _man_at(world: World, sq: Squad, at: Vector3) -> void:
	var man := Soldier.new()
	man.world = world
	man.team = sq.team
	man.life = Soldier.Life.ALIVE
	man.position = at
	man.squad = sq
	sq.members.append(man)


func test_a_squad_put_straight_into_the_list_counts() -> void:
	var world := World.new()
	world.time = 10.0
	var q := world.new_squad(1, 0, "rifle")
	_man_at(world, q, Vector3.ZERO)
	var far := world.new_squad(1, 0, "rifle")
	_man_at(world, far, Vector3(200, 0, 0))
	eq(SquadBrain._friends_near(q, 45.0), 0, "nobody near yet")
	var close := Squad.new()
	close.world = world
	close.team = 1
	close.sid = 77
	world.squads[close.sid] = close
	_man_at(world, close, Vector3(10, 0, 0))
	eq(SquadBrain._friends_near(q, 45.0), 1, "the squad put straight in")
	world.remove_squad(close)
	eq(SquadBrain._friends_near(q, 45.0), 0, "and gone again")
