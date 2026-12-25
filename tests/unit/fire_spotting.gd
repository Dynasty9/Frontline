extends UnitTest
## Firebrands (Fires._brands): a fire at full blaze throws burning embers off
## downwind, past the reach of its heat, and one may start a fire where it
## comes down.


func _world() -> World:
	MapDims.N = 64
	MapDims.SIZE = 64.0
	MapDims.HALF = 32.0
	Nav.N = 64
	Nav.H = 32.0
	HNav.C = 16
	HNav.NC = 4
	var world := World.new()
	world.has_view = false
	world.nav = Nav.new()
	world.rng.seed = 7
	return world


## A structure that's only what the fire looks at: its kind, footprint and
## place in the spatial index (not built into a scene).
func _thing(world: World, kind: String, at: Vector3, size: Vector3, variant := 0) -> Structure:
	var st := Structure.new()
	st.world = world
	st.eid = world.entities.size() + 1
	st.skind = kind
	st.variant = variant
	st.position = at
	st.size = size
	st.foot = Vector2(size.x * 0.5, size.z * 0.5)
	st.radius = st.foot.length() + 0.5
	st.max_hp = 100.0
	st.hp = 100.0
	world.entities[st.eid] = st
	world.structures.append(st)
	world._shash_add(st)
	return st


func test_brands_come_down_downwind_beyond_the_heat() -> void:
	var world := _world()
	var roof := _thing(world, "roof", Vector3.ZERO, Vector3(8, 3, 6))
	roof.fire_k = "roof"
	var fires := Fires.new(world)
	var heat := 2.0 + 3.0 + 1.5  # (_spread's reach off a roof at full blaze)
	var far := 0.0
	for i in 200:
		var p := fires.brand_landing(roof)
		var off := Defs.flat(p - roof.position)
		check(off.normalized().dot(Fires.WIND.normalized()) > 0.3, "a brand came down upwind or across the wind (%s)" % off)
		check(Fires.box_dist(roof, p) > heat - 0.5, "a brand came down within the heat's reach (%.1f m)" % Fires.box_dist(roof, p))
		far = maxf(far, off.length())
	check(far > 20.0, "none was carried any distance (%.1f m at most)" % far)
	world.free()


func test_a_brand_sets_light_to_what_will_burn_and_not_to_stone() -> void:
	var world := _world()
	var fires := Fires.new(world)
	world.fires = fires
	var crates := _thing(world, "crates", Vector3(10, 0, 0), Vector3(2.5, 1.2, 1.25), 1)
	var wall := _thing(world, "low_wall", Vector3(-10, 0, 0), Vector3(4, 1, 0.9), 0)
	var tries := 0
	while crates.burn <= 0.0 and tries < 200:
		fires.land_brand(Vector3(10.5, 0, 0.3))
		tries += 1
	check(crates.burn > 0.0, "brands landing on a crate stack never set it alight")
	eq(world.stats.get("fire_spot", 0), 1, "the spot fire is counted")
	fires.wet = true  # (no grass fire is tried in the rain: this world has no ground to try it on)
	for i in 200:
		fires.land_brand(Vector3(-10.2, 0, 0.2))
	check(wall.burn <= 0.0, "a stone wall caught fire")
	world.free()


func test_rain_damps_the_brands() -> void:
	var world := _world()
	var fires := Fires.new(world)
	var caught := [0, 0]
	for w in 2:
		fires.wet = w == 1
		for i in 60:
			# a fresh crate stack each time, one brand on it
			var crates := _thing(world, "crates", Vector3(-24 + (i % 12) * 4.0, 0, -24 + int(i / 12.0) * 4.0 + w * 2.0), Vector3(1.2, 1.2, 1.25))
			fires.land_brand(crates.position + Vector3(0.2, 0, 0))
			if crates.burn > 0.0:
				caught[w] += 1
			crates.gone = true
	check(caught[0] >= 8, "dry crates hardly ever caught (%d of 60)" % caught[0])
	check(caught[1] * 2 < caught[0], "wet crates caught about as readily as dry (%d to %d of 60)" % [caught[1], caught[0]])
	world.free()


func test_fire_runs_uphill() -> void:
	check(Fires.slope_factor(2.0, 10.0) > 1.4, "a fire hardly favours a one-in-five slope above it")
	check(Fires.slope_factor(-2.0, 10.0) < 0.7, "a fire runs down a slope as readily as along the flat")
	eq(Fires.slope_factor(0.0, 5.0), 1.0, "the flat")
	check(Fires.slope_factor(30.0, 1.0) <= 2.5 and Fires.slope_factor(-30.0, 1.0) >= 0.4, "a cliff is out of bounds")


func test_a_burnt_snag_does_not_catch_again() -> void:
	var world := _world()
	var fires := Fires.new(world)
	var tree := _thing(world, "tree", Vector3.ZERO, Vector3(1, 6, 1))
	tree.built = true
	var snag := _thing(world, "tree", Vector3(12, 0, 0), Vector3(1, 6, 1), 20)
	snag.built = true
	check(tree.fire_kind() == "tree", "a standing tree burns")
	check(not fires.ignite(snag), "one that's only a charred trunk doesn't")
	world.free()
