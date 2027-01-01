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
	for way: Array in [MogadishuMap.TO_CRASH, MogadishuMap.RELIEF, MogadishuMap.WAY_OUT]:
		for i: int in way.size() - 1:
			for u: float in [0.25, 0.5, 0.75]:
				var p := (way[i] as Vector3).lerp(way[i + 1], u)
				check(MogadishuMap.off_street(p) < 0.0, "the way past %s is on a street" % p.round())


func test_the_roadblocks_are_on_the_way_to_the_wreck() -> void:
	for b: Array in MogadishuMap.ROADBLOCKS:
		check(MogadishuMap.off_street(b[0]) < 0.0, "the roadblock at %s is in the street" % (b[0] as Vector3).round())
		check(MogadishuMap.off_route(b[0]) < 3.0, "and on the way")


func test_no_house_stands_in_a_street() -> void:
	for h: Array in MogadishuMap.HOUSES:
		check(MogadishuMap.off_street(h[0]) > 0.0, "the house at %s is off the street" % (h[0] as Vector3).round())
	var plan := MogadishuPlan.HOUSES
	var over := 0
	for i: int in range(0, plan.size(), 6):
		var c := Vector3(plan[i], 0, plan[i + 1])
		var off := MogadishuMap._clears(c, Vector2(plan[i + 2], plan[i + 3]) * 0.5, plan[i + 4])
		if off < -0.9:  # (off_street is to the nearest metre)
			over += 1
			print("house at %s is %.1f m into the street" % [c.round(), -off])
	eq(over, 0, "every house of the plan is off the streets")


## The places the battle is known by, measured on the real map: which way and
## about how far each is from the target house (four fifths of the metres).
func test_the_places_lie_as_they_really_do() -> void:
	var t := MogadishuMap.TARGET
	for it: Array in [["the Olympic Hotel", MogadishuMap.HOTEL, Vector2(-27, 55)], ["the first crash", MogadishuMap.CRASH, Vector2(180, -75)], ["Chalk Four's landing", MogadishuMap.CORNERS[1], Vector2(-12, -41)]]:
		var at: Vector3 = it[1]
		var off := Vector2(at.x - t.x, at.z - t.z).distance_to(it[2])
		check(off < 16.0, "%s is %.0f m from where it should be" % [it[0], off])
	check(MogadishuMap.SECOND.z > MogadishuMap.RENDEZVOUS.z, "the second crash is south of National Street")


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
	var night := TimeOfDay.between("coast_dusk", "coast_night", 0.0)
	eq(night.mood, "coast_dusk", "night falls out of the dusk, not the afternoon the battle began in")


func test_two_men_sit_on_each_side_of_a_little_bird_looking_out() -> void:
	var bird := VehicleModels.build("mh6j", 0, 0)
	eq(bird.bench_seats.size(), 4, "two a side")
	for seat: Transform3D in bird.bench_seats:
		check((-seat.basis.z).x * seat.origin.x > 0.9, "he faces out from his own side")
	bird.root.free()
	var armed := VehicleModels.build("ah6j", 0, 0)
	check(armed.bench_seats.is_empty(), "the armed one has guns where the benches go")
	armed.root.free()


func test_every_letter_on_its_signs_can_be_drawn() -> void:
	for text: String in BuildingCoastTown.SIGNS + ["HOTEL"]:
		for ch: String in text.replace(" ", ""):
			check(not (BuildingFittings._stencil_glyph(ch)[1] as Array).is_empty(), "%s in %s has a shape" % [ch, text])


func test_loose_brick_lies_on_the_ground_not_on_the_box_round_her() -> void:
	var st := Structure.new()
	st.skind = StructureKind.WRECK
	st.size = Vector3(3, 3, 14)
	st.tilt = Vector2(-0.02, 1.2)
	StructureParts.wreck(st)
	eq(st.parts.size(), 1, "on her side she's one low box")
	var phys := PhysicsFx.new(null)
	add_child(phys)
	phys._launch(Vector3(0, 5, 0), Vector3.ONE * 0.3, Color.GRAY, Vector3.ZERO, 20.0, -1)
	var piece: RigidBody3D = phys._chunks[0][0]
	piece.freeze = true
	var box := PhysicsServer3D.body_create()
	phys.hulk_down(box)
	check(not piece.freeze, "a piece already lying on it was left in the air")
	phys.hulk_gone(box)
	check(phys._hulks.is_empty(), "a cleared wreck is still listed")
	PhysicsServer3D.free_rid(box)
	phys.free()
	st.free()
