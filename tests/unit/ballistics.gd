extends UnitTest
## How a round flies (Ballistics): its speed, its time of flight and its fall
## against the published range tables, the zero, what it still does at the
## far end, and that each gun fires the cartridge it should.


func test_every_flat_fire_gun_has_a_cartridge() -> void:
	for id in ["rifle", "ak", "smg", "lmg", "pistol", "hmg", "mmg", "m2", "kpvt", "coax", "minigun", "chaingun", "ac30", "twin35"]:
		check(not Ballistics.of(Defs.WEAPONS[id]).is_empty(), "%s fires a cartridge" % id)
	check(Ballistics.of(Defs.WEAPONS["gmg"]).is_empty(), "a grenade launcher lobs its rounds on an arc of its own")
	eq(Ballistics.of(Defs.WEAPONS["ak"]), Ballistics.CARTRIDGES["7.62x39"], "the AK fires its own round, not the rifle's")


func test_a_556_round_against_the_range_table() -> void:
	var c: Array = Ballistics.CARTRIDGES["5.56"]
	# M855 from a 20 in barrel: ~940 m/s at the muzzle, ~650-720 at 300 m,
	# ~0.4 s to get there; zeroed at 300 m it is a hand high at 100 m and
	# a metre or so low at 500
	var v300 := Ballistics.speed(c, 300.0)
	check(v300 > 630.0 and v300 < 740.0, "speed at 300 m (%.0f m/s)" % v300)
	var t300 := Ballistics.time(c, 300.0)
	check(t300 > 0.35 and t300 < 0.45, "time to 300 m (%.2f s)" % t300)
	near(Ballistics.height(c, 300.0), 0.0, 0.0001, "on the line of sight at its zero")
	var h100 := Ballistics.height(c, 100.0)
	check(h100 > 0.08 and h100 < 0.25, "a little high at 100 m (%.2f m)" % h100)
	var h500 := Ballistics.height(c, 500.0)
	check(h500 < -0.8 and h500 > -1.8, "well under at 500 m (%.2f m)" % h500)
	check(Ballistics.height(c, 700.0) < h500 - 1.0, "and falling away faster beyond")


func test_heavier_rounds_drop_less() -> void:
	var x := 800.0
	var rifle := Ballistics.drop(Ballistics.CARTRIDGES["5.56"], x)
	var fifty := Ballistics.drop(Ballistics.CARTRIDGES["12.7"], x)
	var pistol := Ballistics.drop(Ballistics.CARTRIDGES["pistol"], 100.0)
	check(fifty < rifle, ".50 falls less than 5.56 at 800 m (%.1f vs %.1f m)" % [fifty, rifle])
	check(pistol > Ballistics.drop(Ballistics.CARTRIDGES["5.56"], 100.0) * 3.0, "a pistol round drops far more at 100 m")


func test_damage_falls_off_with_range() -> void:
	var c: Array = Ballistics.CARTRIDGES["5.56"]
	near(Ballistics.dmg_k(c, 0.0), 1.0, 0.0001, "all of it at the muzzle")
	near(Ballistics.dmg_k(c, 100.0), 1.0, 0.0001, "none lost across a firefight's range")
	var far := Ballistics.dmg_k(c, 500.0)
	check(far < 0.75 and far > Ballistics.DMG_FLOOR, "a good part lost at 500 m (%.2f)" % far)
	check(Ballistics.dmg_k(c, 300.0) > far, "less at 300 m (%.2f)" % Ballistics.dmg_k(c, 300.0))
	check(Ballistics.dmg_k(Ballistics.CARTRIDGES["9mm"], 150.0) < Ballistics.dmg_k(c, 150.0), "a pistol-calibre round loses its punch sooner")
	check(Ballistics.dmg_k(Ballistics.CARTRIDGES["12.7"], 800.0) > Ballistics.dmg_k(c, 800.0), "a .50 keeps its punch further")
	near(Ballistics.dmg_k([], 500.0), 1.0, 0.0001, "a gun with no cartridge loses nothing")


func test_misjudged_range_only_tells_far_out() -> void:
	var c: Array = Ballistics.CARTRIDGES["5.56"]
	near(Ballistics.drop_k(c, 60.0, 1.7, Ballistics.RANGE_ERR_EYE), 1.0, 0.0001, "no difference at a firefight's range")
	var prone_far := Ballistics.drop_k(c, 500.0, 0.45, Ballistics.RANGE_ERR_EYE)
	var stand_far := Ballistics.drop_k(c, 500.0, 1.7, Ballistics.RANGE_ERR_EYE)
	check(prone_far < 0.8, "a man lying down at 500 m is hard to range (%.2f)" % prone_far)
	check(stand_far > prone_far, "a standing one less so (%.2f)" % stand_far)
	check(Ballistics.drop_k(c, 500.0, 0.45, Ballistics.RANGE_ERR_SIGHT) > prone_far, "a rangefinder helps")


func test_the_arc_rises_then_falls_through_its_zero() -> void:
	var c: Array = Ballistics.CARTRIDGES["5.56"]
	var pts := Ballistics.arc(c, Vector3.ZERO, Vector3(0, 0, -1), 600.0, 150.0)
	eq(pts.size(), 5, "four pieces of 150 m")
	near(pts[0].y, 0.0, 0.0001, "from the eye")
	check(pts[1].y > 0.0, "over the line at 150 m (%.2f)" % pts[1].y)
	near(pts[2].z, -300.0, 0.001, "300 m along")
	near(pts[2].y, 0.0, 0.0001, "back on the line at the zero")
	check(pts[4].y < -1.5, "well under it at 600 m (%.2f)" % pts[4].y)


func test_a_miss_flies_on_and_falls() -> void:
	var c: Array = Ballistics.CARTRIDGES["5.56"]
	var aim := Vector3(0, 1, -300)
	var p := Ballistics.past(c, Vector3(0, 1, 0), aim, 600.0)
	near(p.z, -600.0, 0.01, "carried on along the line")
	check(p.y < 1.0 - 1.5, "and fallen away under it (%.2f)" % p.y)
	eq(Ballistics.past(c, Vector3(0, 1, 0), aim, 200.0), Vector3(0, 1, -200), "short of the aim: on the line")
	eq(Ballistics.past(c, Vector3(0, 1, 0), Vector3(0, 1, -40), 66.0), Vector3(0, 1, -66), "close in: on the line (a few centimetres off it)")
