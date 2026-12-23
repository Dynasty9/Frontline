extends UnitTest
## A man looking out for a grenade is handed those about his patch of ground
## (GrenadeWatch) rather than every one on the field. He must find the one the
## search through them all found, whatever has been thrown, picked up, thrown
## back or gone off since the tick began.


## The first grenade the search through every projectile stopped at
## (SoldierBrain.grenade_close and SoldierReflexes.react_grenade as they were).
func _found_before(s: Soldier) -> Projectile:
	for g in s.world.projectiles:
		if g.ptype != ProjectileKind.FRAG or g.held_by != null or g.gone:
			continue
		var d := Defs.flat(g.position - s.position).length()
		if d > 7.5 or s.seen_grenades.has(g.eid):
			continue
		if g.flying and g.fuse > 2.2 and d > 4.0:
			continue
		return g
	return null


func _thrown(world: World, rng: RandomNumberGenerator) -> Projectile:
	var g := Projectile.new()
	g.world = world
	g.eid = world.next_eid
	world.next_eid += 1
	g.ptype = ProjectileKind.FRAG if rng.randf() < 0.7 else ProjectileKind.MORTAR
	g.position = Vector3(rng.randf_range(-60.0, 60.0), rng.randf_range(0.0, 5.0), rng.randf_range(-60.0, 60.0))
	g.flying = rng.randf() < 0.5
	g.fuse = rng.randf_range(0.1, 3.4)
	world._register(g)
	return g


func test_a_man_finds_the_grenade_the_whole_search_found() -> void:
	var world := World.new()
	world.has_view = false
	world.combat = Combat.new(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var man := Soldier.new()
	man.world = world
	man.eid = 900001
	var hand := Soldier.new()
	hand.world = world
	hand.eid = 900002
	var all: Array[Projectile] = []
	var found := 0
	var thrown_back := 0
	for tick in 150:
		# (they fly, roll and go off between one turn of the men and the next)
		world.sim_ticks += 1
		for g in world.projectiles:
			g.position += Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
			g.fuse -= 0.05
		for look in 12:
			var live := world.projectiles
			if live.size() < 45:
				all.append(_thrown(world, rng))
			elif rng.randf() < 0.3:
				var out := live[rng.randi_range(0, live.size() - 1)]
				out.gone = true
				world._forget_projectile(out)
			if not live.is_empty():
				var g := live[rng.randi_range(0, live.size() - 1)]
				if g.held_by != null:
					# thrown back from wherever he has got to
					hand.position = Vector3(rng.randf_range(-60.0, 60.0), 0.0, rng.randf_range(-60.0, 60.0))
					g.release_throw(hand, Vector3.ZERO)
					thrown_back += 1
				elif rng.randf() < 0.3:
					g.pick_up(hand)
			# (half the time by one of them, on the very edge of minding it)
			man.position = Vector3(rng.randf_range(-62.0, 62.0), 0.0, rng.randf_range(-62.0, 62.0))
			if look % 2 == 0 and not live.is_empty():
				man.position = live[rng.randi_range(0, live.size() - 1)].position + Vector3(rng.randf_range(7.49, 7.51), 0.0, 0.0).rotated(Vector3.UP, rng.randf_range(-PI, PI))
			man.seen_grenades.clear()
			if not live.is_empty() and look % 3 == 0:
				man.seen_grenades[live[0].eid] = true
			var want := _found_before(man)
			var seen := man.seen_grenades.duplicate()
			check(SoldierBrain.grenade_close(man) == (want != null), "tick %d, look %d: whether there is one" % [tick, look])
			check(is_same(man.bt_g, want), "tick %d, look %d: which one" % [tick, look])
			man.seen_grenades = seen
			check(SoldierReflexes.react_grenade(man, true) == (want != null) and (want == null or man.seen_grenades.has(want.eid)),
					"tick %d, look %d: diving clear of it" % [tick, look])
			found += int(want != null)
	check(found > 300 and found < 1700, "one near him at %d of 1800 looks" % found)
	check(thrown_back > 50, "%d thrown back" % thrown_back)
	for g in all:
		g.free()
	man.free()
	hand.free()
	world.free()


## A man listens for incoming mortar bombs (Soldier._react_shells) only when
## the watch says one is in the air: it must say so whenever one is, whatever
## has been fired, has changed kind or has landed since the tick began.
func test_it_knows_whenever_a_mortar_bomb_is_up() -> void:
	var world := World.new()
	world.has_view = false
	world.combat = Combat.new(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var kinds: Array[String] = [ProjectileKind.FRAG, ProjectileKind.MORTAR, ProjectileKind.SMOKE, ProjectileKind.ARTY]
	var all: Array[Projectile] = []
	var up := 0
	var down := 0
	for tick in 200:
		world.sim_ticks += 1
		for look in 8:
			var live := world.projectiles
			var roll := rng.randf()
			if roll < 0.3 and live.size() < 12:
				all.append(_thrown(world, rng))
			elif roll < 0.6 and not live.is_empty():
				var out := live[rng.randi_range(0, live.size() - 1)]
				out.gone = true
				world._forget_projectile(out)
			elif roll < 0.75 and not live.is_empty():
				live[rng.randi_range(0, live.size() - 1)].ptype = kinds[rng.randi_range(0, kinds.size() - 1)]
			var want := false
			for g in live:
				want = want or g.ptype == ProjectileKind.MORTAR
			check(world.grenades.shells_up() == want, "tick %d, look %d" % [tick, look])
			up += int(want)
			down += int(not want)
	check(up > 200 and down > 200, "one up at %d looks, none at %d" % [up, down])
	for g in all:
		g.free()
	world.free()
