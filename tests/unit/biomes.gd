extends UnitTest
## The country a battle is fought over (Biomes): which one the settings give,
## and a fen's bogs: painted the same from their shapes on every peer, soft
## going for men and worse for vehicles, a place to hide but no cover.


func test_the_settings_choose_the_country() -> void:
	check(Biomes.of({}) == Biomes.VALLEY, "A battle with no country set is fought in the valley, as before")
	check(Biomes.of({"biome": Biomes.MARSH}) == Biomes.MARSH, "A battle set in a fen is fought in one")
	check(Biomes.of({"biome": "atlantis"}) == Biomes.VALLEY, "A country nobody knows is the valley")
	check(Biomes.of({"biome": Biomes.DESERT, "mission": "bridgehead"}) == Biomes.VALLEY, "A mission keeps the ground it was written for")
	check(Biomes.of({"biome": Biomes.STEPPE, "scenario": "attack"}) == Biomes.VALLEY, "A scenario keeps its own ground")
	var drawn := {}
	for s in 40:
		var b := Biomes.of({"biome": Biomes.RANDOM, "seed": s})
		check(b in Biomes.ALL, "A random country is one of the countries")
		check(b == Biomes.of({"biome": Biomes.RANDOM, "seed": s}), "Every peer draws the same country from the seed")
		drawn[b] = true
	check(drawn.size() == Biomes.ALL.size(), "Random battles come in every country")
	check(Biomes.scaled(Biomes.WOODS, Biomes.VALLEY, 9) == 9, "The valley's woods are as many as ever")
	check(Biomes.scaled(Biomes.WOODS, Biomes.DESERT, 9) == 0 and Biomes.dry(Biomes.DESERT) and Biomes.dry(Biomes.STEPPE) and not Biomes.dry(Biomes.MARSH), "A desert has no woods; the desert and the steppe have no mud")
	for b: String in Biomes.ORDER:
		check(Biomes.NAMES.has(b) and Biomes.BLURBS.has(b), "Every choice in the menus has a name and a description: %s" % b)


func test_a_desert_lays_no_mud() -> void:
	var wet := TerrainMap._biome_for(4242, 512, 512)
	var dry := TerrainMap._biome_for(4242, 512, 512, true)
	check(wet.mud.count(TerrainMap.MUD) > 0, "The valley has its muddy patches")
	check(dry.mud.count(TerrainMap.MUD) == 0, "There's no mud in the desert")
	check(dry.image.get_data() == wet.image.get_data(), "The ground's own noise is the same either way")


func test_a_bog_is_painted_alike_everywhere_and_is_hard_going() -> void:
	var world := World.new()
	world.terrain = TerrainMap.new(world)
	world.water = WaterMap.new(world)
	var tm: TerrainMap = world.terrain
	var w: WaterMap = world.water
	var c := Vector3(100, 0, -60)
	w.bogs = [{"c": c, "r": 30.0, "s": 3.0, "k": 1.8, "a": 0.4}]
	# (a road across it, on its causeway)
	var road := tm.idx_of(c + Vector3(0, 0, 0.5))
	tm.base[road] = TerrainMap.ROAD
	var far := c + Vector3(300, 0, 0)
	tm.base[tm.idx_of(far)] = TerrainMap.GROUND  # (whatever the noise laid there)
	var changed := w.paint_bogs()
	check(changed.size() > 2000, "A bog sixty metres across is a lot of ground")
	check(tm.kind_at(c + Vector3(2, 0, 2)) == TerrainMap.BOG, "Its heart is bog")
	check(tm.kind_at(c + Vector3(0, 0, 0.5)) == TerrainMap.ROAD, "A road crosses it on its causeway")
	check(tm.kind_at(far) == TerrainMap.GROUND, "Far off it's firm ground")
	var heart := c + Vector3(2, 0, 2)
	check(tm.speed_mul(heart, true, false) < tm.speed_mul(heart, true, true), "Wheels sink deeper than tracks")
	check(tm.speed_mul(heart, true, true) < 0.4, "A tank crawls through a bog")
	check(tm.speed_mul(heart, false) > tm.speed_mul(heart, true, true), "A man gets through it better than a tank")
	check(tm.hit_mul(heart, Vector3.ZERO, true) < tm.hit_mul(far, Vector3.ZERO, true), "Lying in the reeds is harder to hit than out in the open")
	check(tm.concealment(heart) < 1.0, "The reeds hide a man")
	check(tm.cover_at(heart) == TerrainMap.NONE, "But they stop no bullet")
	check(tm.nav_weight(tm.idx_of(heart), true) > tm.nav_weight(tm.idx_of(far), true) * 3.0, "A driver goes round a bog if he can")
	# painted again (a joining peer, or the host after the roads come) it's the same bog
	var first := tm.bog.duplicate()
	check(w.paint_bogs().is_empty(), "Painting the same bog again changes nothing")
	check(tm.bog == first, "Every peer paints the same bog")
	# and from the shapes the host sends, a client paints it alike
	var client := World.new()
	client.terrain = TerrainMap.new(client)
	client.water = WaterMap.new(client)
	(client.water as WaterMap).from_dict(w.to_dict())
	(client.terrain as TerrainMap).base[road] = TerrainMap.ROAD
	(client.water as WaterMap).paint_bogs()
	check((client.terrain as TerrainMap).bog == first, "A client paints the host's bog from its shape")
	# taken away, nothing's left of it
	w.bogs = []
	w.paint_bogs()
	check(tm.kind_at(heart) == TerrainMap.GROUND, "A bog that's gone leaves firm ground")
	client.free()
	world.free()


func test_herons_and_cranes_stand_tall() -> void:
	var heron := WildlifeModels.wader_mesh(false).get_aabb()
	var crane := WildlifeModels.wader_mesh(true).get_aabb()
	check(heron.size.y > 0.8 and heron.size.y < 1.2, "A heron stands about a metre tall: %s" % heron.size)
	check(crane.size.y > heron.size.y, "A crane stands taller still: %s" % crane.size)
	check(heron.position.y > -0.01, "Both stand on their feet, not in the ground")
	check(Wildlife.BLUE_ODDS > 0.0 and Wildlife.BLUE_ODDS < 0.2, "A great blue heron is a rare sight")
	eq(float(Wildlife.CRANE_ODDS[Biomes.DESERT]), 0.0, "No cranes in the desert")
	check(float(Wildlife.CRANE_ODDS[Biomes.MARSH]) > float(Wildlife.CRANE_ODDS[Biomes.VALLEY]), "Cranes are commonest out on the marshes")
	for b: String in Biomes.ALL:
		check(Wildlife.HERON_ODDS.has(b) and Wildlife.CRANE_ODDS.has(b) and Wildlife.EAGLE_ODDS.has(b), "Every country says how often it sees each (%s)" % b)
