extends UnitTest
## The Battle of 73 Easting: its place in the Battles campaign, the ground it
## is fought on (EastingMap) and the vehicles only it fields. The battle itself
## is played through by missions.test.mjs.

const ARMY := ["m1a1", "m3a2", "t72m1", "bmp1", "zu23_gun"]


func test_battles_are_listed_apart_and_in_the_order_they_were_fought() -> void:
	var was := ""
	for m: Dictionary in MissionList.battles():
		check(String(m.battle) >= was, "%s comes after the battle before it" % m.key)
		was = String(m.battle)
		for k: String in ["date", "place", "biome", "arena"]:
			check(m.has(k), "%s has its %s" % [m.key, k])
	check(MissionList.battles().any(func(m: Dictionary) -> bool: return m.key == "easting"), "73 Easting is one of them")
	check(not MissionList.battles().any(func(m: Dictionary) -> bool: return m.key == "bridgehead"), "an invented operation isn't")


func test_a_mission_s_country_is_its_own() -> void:
	eq(Biomes.of({"mission": "easting"}), Biomes.DESERT, "73 Easting is in the desert")
	eq(Biomes.of({"mission": "bridgehead", "biome": "desert"}), Biomes.VALLEY, "the rest stay where they were")


func test_its_vehicles_are_fielded_nowhere_else() -> void:
	for k: String in ARMY:
		check(bool(Defs.VEHICLES[k].get("campaign", false)), "%s is the campaign's own" % k)
		for menu: Variant in [Defs.BUILDINGS.factory.produces]:
			check(not str(menu).contains("\"%s\"" % k), "no factory builds the %s" % k)


func test_the_first_line_is_hidden_until_the_crest() -> void:
	var flat := FastNoiseLite.new()
	flat.frequency = 0.0  # (the shape alone, without the dunes)
	var eye := 2.2
	var target := 1.6
	for z: float in EastingMap.LINE_Z:
		var there := EastingMap.height(EastingMap.LINE_X, z, flat, []) + target
		check(not _sees(-150.0, z, eye, there, flat), "the tank at %d is out of sight from the west" % int(z))
		check(_sees(EastingMap.RIDGE_X + 14.0, z, eye, there, flat), "and in full view from the crest")


func _sees(from_x: float, z: float, eye: float, there: float, dunes: FastNoiseLite) -> bool:
	var here := EastingMap.height(from_x, z, dunes, []) + eye
	for i: int in range(1, 60):
		var t := i / 60.0
		if EastingMap.height(lerpf(from_x, EastingMap.LINE_X, t), z, dunes, []) > lerpf(here, there, t):
			return false
	return true


func test_the_battle_ends_at_73() -> void:
	check(absf(EastingMap.at_easting(73.0) - EastingMap.RESERVE.x) < 10.0, "the reserve lies at 73 Easting")
	eq(EastingMap.coil().size(), EastingMap.COIL, "a tank for every place in the ring")
