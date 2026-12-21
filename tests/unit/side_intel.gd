extends UnitTest
## The side's map intel (Rules.team_summary) takes each enemy's freshest
## report from the squads' flat copies of what they know (Rules.reported,
## SideIntel natively), and looks at the man only once it has it. That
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
	var intel := {}
	var told := Rules.reported(squads, now)
	for id: Variant in told:
		eq(told[id][1], "inf", "a man is shown as infantry")
		intel[id] = [told[id][0], told[id][2]]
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


## What a side has in the field is counted for both sides in one pass.
func test_each_side_is_counted_on_its_own() -> void:
	var world := World.new()
	var rules := Rules.new(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var want := [0, 0]
	for i in 200:
		var man := Soldier.new()
		man.world = world
		man.team = rng.randi_range(-1, 1)
		man.life = [Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD, Soldier.Life.SURRENDER, Soldier.Life.HIDDEN][rng.randi_range(0, 4)]
		man.hidden_reason = ["", "tent", "tunnel_wait", "tunnel_travel", "vehicle"][rng.randi_range(0, 4)]
		if rng.randf() < 0.1:
			man.udef = {"bearer": true}
		world.soldiers.append(man)
		var counts := man.life == Soldier.Life.ALIVE or man.life == Soldier.Life.DOWNED \
				or (man.life == Soldier.Life.HIDDEN and man.hidden_reason in ["tent", "tunnel_wait", "tunnel_travel"])
		if man.team >= 0 and counts and not man.is_bearer():
			want[man.team] += 1
	check(want[0] > 20 and want[1] > 20, "men on both sides count: %s" % [want])
	eq(Array(rules.used_by_side()), want, "both sides at once")
	eq([rules.used(0), rules.used(1)], want, "and each asked for")
