extends UnitTest
## The side's map intel (Rules.team_summary) takes each enemy's freshest
## report from the squads' flat copies of what they know
## (Squad.freshest_contacts), and looks at the man only once it has it. That
## must give what going over every squad's `known` gave: the same enemies,
## where the freshest report put them, how old it is, in the same order,
## whatever mix of shared, stale, fallen and gone contacts the squads hold.


## The intel as it was gathered before: every report's man checked first.
func _as_before(squads: Array[Squad], now: float) -> Dictionary:
	var intel := {}
	for s in squads:
		for id: Variant in s.known:
			var k: Dictionary = s.known[id]
			var e: Variant = k.e
			if e == null or e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
				continue
			var age: float = now - float(k.t)
			if age > 90.0 or (intel.has(id) and float(intel[id][1]) <= age):
				continue
			intel[id] = [k.pos, age]
	return intel


## The way team_summary gathers it now.
func _as_now(squads: Array[Squad], now: float) -> Dictionary:
	var fresh_age := {}
	var fresh_pos := {}
	var fresh_e := {}
	for s in squads:
		s.freshest_contacts(now, 90.0, fresh_age, fresh_pos, fresh_e)
	var intel := {}
	for id: Variant in fresh_e:
		var e: Variant = fresh_e[id]
		if e == null or e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
			continue
		intel[id] = [fresh_pos[id], fresh_age[id]]
	return intel


func test_the_same_intel_in_the_same_order_as_going_over_every_report() -> void:
	var world := World.new()
	world.time = 100.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var men: Array[Soldier] = []
	for i in 60:
		var man := Soldier.new()
		man.world = world
		man.eid = i + 1
		men.append(man)
	var squads: Array[Squad] = []
	for i in 8:
		var squad := Squad.new()
		squad.world = world
		squads.append(squad)
	var found := 0
	for step in 80:
		world.time += 0.5
		for n in 12:
			var man := men[rng.randi_range(0, men.size() - 1)]
			man.position = Vector3(rng.randf_range(-200.0, 200.0), 0.0, rng.randf_range(-200.0, 200.0))
			squads[rng.randi_range(0, squads.size() - 1)].report(man)
		# (men fall, go, get up again; reports go stale and are forgotten)
		var hit := men[rng.randi_range(0, men.size() - 1)]
		hit.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD][rng.randi_range(0, 3)]
		hit.gone = rng.randf() < 0.05
		if step % 9 == 8:
			squads[rng.randi_range(0, squads.size() - 1)]._forget_stale_contacts()
		# (and now and then the same moment twice, so reports tie)
		if step % 7 == 0:
			world.time -= 0.5
		var was := _as_before(squads, world.time)
		var now := _as_now(squads, world.time)
		eq(now.keys(), was.keys(), "step %d: the same enemies, in the same order" % step)
		eq(now.values(), was.values(), "step %d: where and how long ago" % step)
		found += now.size()
	check(found > 200, "enemies on the map over the run: %d" % found)
