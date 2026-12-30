extends UnitTest
## The Battle of Mogadishu: its city (MogadishuMap), the vehicles only it
## fields and how its men are dressed (PeriodDress). The battle itself is
## played through by missions.test.mjs.

const TASK_FORCE := ["mh60l", "mh6j", "ah6j", "ranger_hmmwv", "m923", "condor", "m48a5"]


func test_it_comes_after_73_easting() -> void:
	var keys := MissionList.battles().map(func(m: Dictionary) -> String: return m.key)
	check(keys.find("mogadishu") > keys.find("easting"), "the battles are in the order they were fought")


func test_its_vehicles_are_fielded_nowhere_else() -> void:
	for k: String in TASK_FORCE:
		check(bool(Defs.VEHICLES[k].get("campaign", false)), "%s is the campaign's own" % k)
		check(not str(Defs.BUILDINGS.factory.produces).contains("\"%s\"" % k), "no factory builds the %s" % k)
	for k: String in MogadishuMission.COLUMN:
		check(Defs.VEHICLES.has(k), "%s in the relief column exists" % k)


func test_the_way_to_the_wreck_and_out_is_along_streets() -> void:
	for way: Array in [MogadishuMap.TO_CRASH.slice(1), MogadishuMap.WAY_OUT]:
		for i: int in way.size() - 1:
			var mid := (way[i] as Vector3).lerp(way[i + 1], 0.5)
			check(MogadishuMap.off_street(mid) < 0.0, "the way past %s is on a street" % mid.round())


func test_the_roadblocks_are_on_the_way_to_the_wreck() -> void:
	for b: Array in MogadishuMap.ROADBLOCKS:
		check(MogadishuMap.off_street(b[0]) < 0.0, "the roadblock at %s is in the street" % (b[0] as Vector3).round())
		check(MogadishuMap.off_route(b[0]) < 3.0, "and on the way")


func test_no_house_stands_in_a_street() -> void:
	for h: Array in MogadishuMap.HOUSES:
		check(MogadishuMap.off_street(h[0]) > 0.0, "the house at %s is off the street" % (h[0] as Vector3).round())


func test_the_streets_drift() -> void:
	for i: int in [0, 2, 3, 4, 6]:
		check(absf(MogadishuMap.ns_x(i, 90.0) - MogadishuMap.ns_x(i, 180.0)) > 0.05, "street %d isn't ruled" % i)


func test_men_are_dressed_for_1993_only_there() -> void:
	var now := SoldierGear.outfit("rifleman", 0, 1)
	PeriodDress.on = PeriodDress.MOGADISHU
	var then := SoldierGear.outfit("rifleman", 0, 1)
	var street := SoldierGear.outfit("fighter", 1, 3)
	var k := {"swat_pattern": "slate_digital"}
	PeriodDress.palette(k, 0, "rifleman", 5)
	PeriodDress.on = ""
	check(str(now) != str(then), "a Ranger isn't dressed as a soldier of this war")
	eq(k.swat_pattern, "desert", "he's in desert uniform")
	for hard: String in ["helmet", "steel_helmet", "netted_helmet", "flak_vest", "carrier"]:
		check(not street.has(hard), "the militia have no %s" % hard)
	eq(str(SoldierGear.outfit("rifleman", 0, 1)), str(now), "and the next battle is this war's again")


func test_a_light_can_turn_twice() -> void:
	var night := TimeOfDay.between("dusk", "night", 0.0)
	eq(night.mood, "dusk", "night falls out of the dusk, not the afternoon the battle began in")


func test_two_men_sit_on_each_side_of_a_little_bird_looking_out() -> void:
	var bird := VehicleModels.build("mh6j", 0, 0)
	eq(bird.bench_seats.size(), 4, "two a side")
	for seat: Transform3D in bird.bench_seats:
		check((-seat.basis.z).x * seat.origin.x > 0.9, "he faces out from his own side")
	bird.root.free()
	var armed := VehicleModels.build("ah6j", 0, 0)
	check(armed.bench_seats.is_empty(), "the armed one has guns where the benches go")
	armed.root.free()
