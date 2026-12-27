extends UnitTest
## A squad's morale counts the friends about it (SquadBrain._friends_near)
## from its own team's squads only, and passes over a squad whose centre is
## already known to be too far off, or past the three that count, without
## looking at its men. That must not change what morale sees: no friends, or
## how many up to three, the same as checking every squad in the world (the
## way it was written before). A squad's centre does for it while it is under a
## second old, as each squad works its own out twice a second.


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
		if sq.body.middle_t == world.time:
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
		for sq: Squad in world.squads.values():
			if not known.has(sq.sid):
				sq.body.middle_t = -1.0
		var now := SquadBrain._friends_near(q, r)
		eq(now == 0, before == 0, "no friends, or some (trial %d)" % trial)
		eq(mini(now, 3), mini(before, 3), "friends up to three (trial %d)" % trial)
		counts[mini(before, 3)] += 1
	# (the trials see no friends, a few and more than three)
	check(counts[0] > 0 and counts[3] > 0, "a spread of answers: %s" % counts)


## Squad.centroid as it was in script: its members in turn.
func _middle_in_script(sq: Squad) -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for m in sq.members:
		if is_instance_valid(m) and not m.gone and m.life != Soldier.Life.DEAD and m.life != Soldier.Life.HIDDEN:
			c += m.position
			n += 1
	return sq.order_pos if n == 0 else c / n


## Men join, change squads, die, hide, leave the battle and are freed, and each
## squad's middle stays what its members make it, to the bit.
func test_a_squads_middle_is_its_members() -> void:
	var world := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var squads: Array[Squad] = []
	var men: Array[Soldier] = []
	for i in 8:
		var sq := world.new_squad(i % 2, 0, "rifle")
		sq.order_pos = Vector3(i, 2.0, -i)
		squads.append(sq)
	var empty := 0
	for trial in 600:
		world.time += 1.0 / 30.0
		var sq := squads[rng.randi_range(0, squads.size() - 1)]
		match rng.randi_range(0, 6) if men.size() > 12 else 0:
			0, 1:
				var man := Soldier.new()
				man.world = world
				man.position = Vector3(rng.randf_range(-900.0, 900.0), rng.randf_range(0.0, 60.0), rng.randf_range(-900.0, 900.0))
				sq.add(man)
				men.append(man)
			2:
				var man := men[rng.randi_range(0, men.size() - 1)]
				if man.squad != null:
					man.squad.remove(man)
				sq.add(man)
			3:
				men[rng.randi_range(0, men.size() - 1)].life = rng.randi_range(0, 5)
			4:
				var man: Soldier = men.pop_at(rng.randi_range(0, men.size() - 1))
				man.gone = true  # (as World.despawn)
				if man.squad != null:
					man.squad.members.erase(man)
				if rng.randf() < 0.5:
					man.free()
			5:
				for man in men:
					man.position += Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0))
			6:
				for man in sq.members:
					man.life = Soldier.Life.DEAD
		world.time += 1.0 / 30.0
		for o in squads:
			var by_members := _middle_in_script(o)
			empty += int(by_members == o.order_pos)
			eq(o.centroid(), by_members, "its middle (trial %d)" % trial)
	check(empty > 0, "some squads with nobody left to take it from")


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


## SquadBrain.morale_tick as it was before it waited to ask: the friends
## about it looked for on every tick. Returns the morale it leaves.
func _morale_as_before(q: Squad, dt: float) -> float:
	var alive := q.alive_members()
	var supp := SquadBrain.avg_supp(alive)
	var dug := 0
	var nerve := 0.0
	var disc := 0.0
	for m in alive:
		if m._gy < -0.6 or (m.at_cover and m.cover_mat >= Cover.HARD):
			dug += 1
		nerve += m.nerve_now()
		disc += m.disc
	nerve /= alive.size()
	disc /= alive.size()
	var contact := q.in_combat()
	var drain := 0.0
	if supp > 30.0:
		drain += (supp - 30.0) / 70.0 * 1.4
	if SquadBrain._armour_threat(q, alive):
		drain += 0.9
	var ld: Variant = q.leader
	var led: bool = is_instance_valid(ld) and not ld.gone and ld.life == Soldier.Life.ALIVE
	if not led:
		drain += 0.2
	if dug * 2 >= alive.size():
		drain *= 0.5
	elif q.plan != null and q.plan.support_set:
		drain *= 0.7
	var friends := SquadBrain._friends_near(q, 45.0)
	if friends == 0 and contact:
		drain += 0.15
	var rec := 0.0
	if not contact:
		rec = 1.4 + (0.8 if SquadBrain._near_fob(q, 45.0) else 0.0)
	elif supp < 15.0:
		rec = 0.35
	if led:
		rec *= 1.25
	rec += 0.2 * mini(friends, 3)
	drain *= clampf(1.0 - 0.3 * nerve, 0.6, 1.5)
	drain *= Veterancy.drain_mult(q.vet)
	rec *= clampf(1.0 + 0.25 * disc, 0.7, 1.4)
	var b := SquadBrain.base_morale(q)
	var m2 := q.morale - drain * dt
	if m2 < b:
		m2 = minf(b, m2 + rec * dt)
	elif not contact:
		m2 = maxf(b, m2 - 0.15 * dt)
	return clampf(m2, 0.0, 100.0)


## Morale asks for the friends about a squad only in contact or below its
## usual morale, the only times they count; it must come out the same, to
## the bit, as asking every time: steady, shaken, in contact or not, led or
## not, with friends about or alone.
func test_morale_the_same_as_asking_for_friends_every_tick() -> void:
	var world := World.new()
	world.rules = Rules.new(world)
	world.time = 30.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	for trial in 400:
		world.time += 0.5
		if world.squads.size() < 12 or rng.randf() < 0.1:
			var sq := world.new_squad(rng.randi_range(0, 1), 0, "rifle")
			var at := Vector3(rng.randf_range(-60.0, 60.0), 0.0, rng.randf_range(-60.0, 60.0))
			for i in rng.randi_range(1, 6):
				_man_at(world, sq, at + Vector3(rng.randf_range(-5.0, 5.0), 0.0, rng.randf_range(-5.0, 5.0)))
			if rng.randf() < 0.7:
				sq.leader = sq.members[0]
		var q: Squad = world.squads.values()[rng.randi_range(0, world.squads.size() - 1)]
		if not q.has_alive_members():
			continue
		for m in q.members:
			m.suppression = rng.randf_range(0.0, 100.0) if rng.randf() < 0.4 else 0.0
			m.disc = rng.randf_range(-1.0, 1.0)
			m.nerve = rng.randf_range(-1.0, 1.0)
		q.vet = rng.randi_range(0, 3)
		var b := SquadBrain.base_morale(q)
		q.morale = [b, b + rng.randf_range(0.0, 20.0), b - rng.randf_range(0.0, 40.0), rng.randf_range(0.0, 100.0)][rng.randi_range(0, 3)]
		if rng.randf() < 0.4:
			q.report_pos(q.centroid() + Vector3(30, 0, 0))  # shot at: in contact
		var contact := q.in_combat()
		var start := q.morale
		var before := _morale_as_before(q, 0.5)
		q.morale = start
		SquadBrain.morale_tick(q, 0.5)
		eq(q.morale, before, "morale (trial %d)" % trial)
		seen["contact" if contact else ("below" if start < b else "steady")] = true
		seen["friends" if SquadBrain._friends_near(q, 45.0) > 0 else "alone"] = true
		# (the shot heard wears off, so the next trial may be out of contact)
		q.heard.clear()
		q._set_combat(-1.0, false)
	eq(seen.size(), 5, "in contact, below and steady, with friends and alone: %s" % seen.keys())


func test_a_centre_does_for_a_second() -> void:
	var world := World.new()
	world.time = 10.0
	var q := world.new_squad(1, 0, "rifle")
	_man_at(world, q, Vector3.ZERO)
	var friends := world.new_squad(1, 0, "rifle")
	_man_at(world, friends, Vector3(10, 0, 0))
	eq(SquadBrain._friends_near(q, 45.0), 1, "close by")
	friends.members[0].position = Vector3(200, 0, 0)
	world.time = 10.9
	eq(SquadBrain._friends_near(q, 45.0), 1, "where they were less than a second ago")
	eq(friends.centroid(), Vector3(200, 0, 0), "asked for itself, their centre is this tick's")
	world.time = 11.0
	eq(SquadBrain._friends_near(q, 45.0), 0, "and does for the next to ask")
	friends.members[0].position = Vector3(10, 0, 0)
	world.time = 12.5
	eq(SquadBrain._friends_near(q, 45.0), 1, "over a second old: worked out again")
