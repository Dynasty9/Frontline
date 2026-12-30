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
	var told := SideSummary.reported(squads, now)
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


## The host sums up only the sides some player is shown (Rules.sides_read):
## the others get nothing, but what their eyes have seen is still forgotten in
## its time, as the battle itself goes by it.
func test_a_side_nobody_watches_is_not_summed_up() -> void:
	var world := World.new()
	world.has_view = false
	world.local_team = -1
	world.time = 200.0
	var rules := Rules.new(world)
	world.rules = rules
	var men: Array[Soldier] = []
	for t in 2:
		var squad := Squad.new()
		squad.world = world
		squad.team = t
		squad.sid = t + 1
		world.squads[squad.sid] = squad
		var own := Soldier.new()
		own.world = world
		own.team = t
		squad.members.append(own)
		world.soldiers.append(own)
		for i in 4:
			var foe := Soldier.new()
			foe.world = world
			foe.team = 1 - t
			foe.eid = 10 * (t + 1) + i
			foe.position = Vector3(i, 0.0, t)
			men.append(foe)
			if i == 0:
				squad.report(foe)
	var sight := func() -> void:
		for t in 2:
			rules.sighted[t].clear()
			for i in 4:
				# (one seen lately, one long ago, one fallen since, one gone)
				var foe := men[t * 4 + i]
				rules.sighted[t][foe.eid] = [foe, foe.position, world.time - (100.0 if i == 1 else 5.0)]
				foe.life = Soldier.Life.DEAD if i == 2 else Soldier.Life.ALIVE
				foe.gone = i == 3
	var players := Net.players
	Net.players = {7: {"team": 0}, 8: {"team": 1}, 9: {"team": -1}}
	sight.call()
	var both: Array = rules.team_summary(true)
	var kept: Array = rules.sighted.duplicate(true)
	eq((both[0].intel as Array).size(), 1, "the one enemy side 0 still knows of")
	eq((both[1].sq as Dictionary).size(), 1, "and side 1's squad's orders")
	eq([kept[0].keys(), kept[1].keys()], [[10], [20]], "the rest are forgotten")
	for watched: Array in [[[], [{}, {}]], [[7], [both[0], {}]], [[8], [{}, both[1]]], [[7, 8], both], [[9], both], [[7, 9], both]]:
		world.ready_peers = watched[0]
		sight.call()
		eq(rules.team_summary(), watched[1], "players %s" % [watched[0]])
		eq(rules.sighted, kept, "players %s: the same enemies are forgotten" % [watched[0]])
	world.ready_peers = [7]
	world.god_peers[7] = true
	eq(rules.sides_read(), 3, "a player seeing everything gets both")
	world.god_peers.clear()
	world.fogless_peers[7] = true
	eq(rules.sides_read(), 3, "so does one with the fog of war off")
	world.fogless_peers.clear()
	world.ready_peers = []
	world.local_team = 1
	eq(rules.sides_read(), 2, "the host's own player")
	world.has_view = true
	eq(rules.sides_read(), 3, "a host with a map of its own")
	Net.players = players
