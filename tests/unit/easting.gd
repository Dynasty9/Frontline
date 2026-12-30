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
	for t: Array in EastingMap.LINE:
		var at: Vector3 = t[0]
		var there := EastingMap.height(at.x, at.z, flat, []) + target
		check(not _sees(-150.0, at, eye, there, flat), "the tank at %d is out of sight from the west" % int(at.z))
		check(_sees(EastingMap.RIDGE_X + 14.0, at, eye, there, flat), "and in full view from the crest")


func test_nothing_is_dug_in_to_a_ruler() -> void:
	var line := EastingMap.LINE
	var gaps := {}
	for i: int in range(1, line.size()):
		gaps[roundi((line[i][0] as Vector3).z - (line[i - 1][0] as Vector3).z)] = true
		check(absf((line[i][0] as Vector3).x - (line[i - 1][0] as Vector3).x) > 4.0, "tank %d isn't level with the one beside it" % i)
	eq(gaps.size(), line.size() - 1, "no two gaps in the first line are the same")


func _sees(from_x: float, at: Vector3, eye: float, there: float, dunes: FastNoiseLite) -> bool:
	var z := at.z
	var here := EastingMap.height(from_x, z, dunes, []) + eye
	for i: int in range(1, 60):
		var t := i / 60.0
		if EastingMap.height(lerpf(from_x, at.x, t), z, dunes, []) > lerpf(here, there, t):
			return false
	return true


func test_the_battle_ends_at_73() -> void:
	check(absf(EastingMap.at_easting(73.0) - EastingMap.RESERVE.x) < 10.0, "the reserve lies at 73 Easting")
	eq(EastingMap.coil().size(), EastingMap.COIL.size(), "a tank for every place in the ring")


func test_the_light_goes_from_the_storm_to_the_dusk() -> void:
	var from := TimeOfDay.between("sandstorm", "sand_dusk", 0.0)
	var half := TimeOfDay.between("sandstorm", "sand_dusk", 0.5)
	var to := TimeOfDay.between("sandstorm", "sand_dusk", 1.0)
	check((from.sun as Vector2).x > (half.sun as Vector2).x and (half.sun as Vector2).x > (to.sun as Vector2).x, "the sun goes down")
	eq(to.mood, "sand_dusk", "and it ends in the dusk's own light")


func test_the_burning_wells_stand_clear_of_the_battle() -> void:
	var on_the_map := 0
	for f: Array in Missions.wells("easting"):
		var p: Vector3 = f[0]
		if not OilFires.near(p):
			continue
		on_the_map += 1
		for t: Array in EastingMap.LINE:
			check(Defs.flat(p - (t[0] as Vector3)).length() > 80.0, "the well at %s is clear of the first line" % p)
		check(Defs.flat(p - EastingMap.RESERVE).length() > 80.0, "and of the reserve")
		check(not EastingMap._on_road(p, 60.0), "and of the road")
	check(on_the_map >= 4, "some can be driven up to")
	eq(Missions.wells("bridgehead").size(), 0, "no other mission has any")


func test_the_wells_smoke_is_seen_through_the_dust_not_the_fog() -> void:
	for sh: Shader in [OilFires.SMOKE, OilFires.FLAME]:
		for part: String in ["fog_disabled", "uniform vec3 veil_col", "veil_glow * veil_sun"]:
			check(sh.code.contains(part), "%s takes \"%s\"" % [sh.resource_path.get_file(), part])


func test_the_wells_smoke_spreads_as_the_wind_takes_it() -> void:
	var ribbon := OilFires.smoke_ribbon(30.0, 0.4)
	var a := ribbon.surface_get_arrays(0)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var wide: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	for i: int in range(2, at.size(), 2):
		check(at[i].y > at[i - 2].y, "it is still rising at step %d" % (i / 2))
		check(wide[i].x > wide[i - 2].x, "and wider than it was")
	var off := Defs.flat(at[-1])
	check(off.length() > 200.0 and off.normalized().dot(Defs.flat(Fires.WIND).normalized()) > 0.99, "and goes off downwind")


func test_the_pipeline_s_lengths_meet() -> void:
	var half := Vector3(BuildingOilfield.SPAN * 0.5, 0, 0)
	var l := BuildingOilfield.lie(-0.4, 0.9)
	check((l * -half).is_equal_approx(-half + Vector3(0, -0.4, 0)) and (l * half).is_equal_approx(half + Vector3(0, 0.9, 0)), "each end is on its own ground")


func test_no_two_wells_beside_each_other_burn_alike() -> void:
	var wells := Missions.wells("easting")
	var kinds := {}
	for i: int in wells.size():
		check(OilFires.KINDS.has(wells[i][2]), "well %d burns in a way there is" % i)
		kinds[wells[i][2]] = true
		var nearest := -1
		for j: int in wells.size():
			if j != i and (nearest < 0 or (wells[i][0] as Vector3).distance_to(wells[j][0]) < (wells[i][0] as Vector3).distance_to(wells[nearest][0])):
				nearest = j
		var a := float(wells[i][1])
		var b := float(wells[nearest][1])
		check(wells[i][2] != wells[nearest][2] and maxf(a, b) / minf(a, b) > 1.2, "well %d (%s, %d m) and its neighbour (%s, %d m)" % [i, wells[i][2], a, wells[nearest][2], b])
	eq(kinds.size(), OilFires.KINDS.size(), "and every way is seen")


func test_an_abrams_gun_holds_its_line_as_the_hull_rocks() -> void:
	for tilt: Vector3 in [Vector3(0.06, 0, 0), Vector3(-0.05, 1.1, 0.04), Vector3(0.03, -2.4, -0.06)]:
		for yaw: float in [0.0, 0.8, 2.9]:
			for level: float in [0.0, 0.04]:
				var ring := Basis.from_euler(tilt) * Basis(Vector3.UP, yaw)
				var gun := -(ring * Basis(Vector3.RIGHT, Vehicle.held_pitch(ring, level))).z
				near(asin(gun.y), level, 0.001, "hull at %s, turret at %.1f" % [tilt, yaw])


func test_a_hurt_tank_leaks_haze_and_a_burning_one_pours_smoke() -> void:
	var vfx := Vfx.new()
	add_child(vfx)
	var deck := vfx.fire_views.make_burner(0.7, true)
	add_child(deck)
	var smoke := deck.get_node("Smoke") as GeometryInstance3D
	vfx.fire_views.set_burning(deck, 0.0, 0.6)
	check(smoke.material_override == vfx.dust_smoke_mat and float(Mats.get_inst(smoke, &"smoke_density")) < 0.5, "hurt: thin, soft wisps")
	vfx.fire_views.set_burning(deck, 0.8, 1.0)
	check(smoke.material_override == vfx.flare_smoke_mat and float(Mats.get_inst(smoke, &"smoke_density")) > 0.9, "alight: thick billows")
	vfx.free()
	deck.free()


func test_a_film_s_dart_leaves_the_gun_and_arrives_on_time() -> void:
	eq(RoundRide.gone(-0.2, 1.0), 0.0, "still in the barrel")
	eq(RoundRide.gone(1.0, 1.0), 1.0, "there when the script lands the blow")
	check(RoundRide.gone(0.5, 1.0) < 0.5, "slow off the gun, fast at the end")


func test_a_film_s_dart_clears_the_ground() -> void:
	var from := Vector3(0, 2, 0)
	var to := Vector3(60, 2, 0)
	eq(RoundRide.bow(from, to, func(_p: Vector3) -> float: return 0.0), 0.0, "straight across the flat")
	var hump := func(p: Vector3) -> float: return 3.0 if absf(p.x - 20.0) < 4.0 else 0.0
	var most := RoundRide.bow(from, to, hump)
	var over := 2.0 + 4.0 * most * (20.0 / 60.0) * (40.0 / 60.0)
	check(over >= 3.0 + RoundRide.CLEAR - 0.05, "and over what's in the way (%.2f)" % over)


func test_a_shot_goes_with_a_round_or_by_a_path() -> void:
	check(RoundRide.rides({"round": 3, "into": 4}) and RoundRide.rides({"missile": 3, "into": 4}), "these go with one")
	check(not RoundRide.rides({"on": 3, "path": "0,0,0,10,-5,0"}), "this doesn't")
