extends UnitTest
## Missile defence on its own (no battle): what a tank's active protection
## makes of a round in its last metres, which rounds a gun truck takes for its
## own, and what the roster gives each.

const TROPHY := {"n": 4, "cd": 1.5, "arc": PI, "elev": 0.95, "p": 0.9}
const AFGHANIT := {"n": 6, "cd": 0.8, "arc": 2.1, "elev": 0.25, "p": 0.9}
const CENTRE := Vector3(0, 1.4, 0)
const FACING := Vector3(0, 0, -1)
const HULL := 4.4


func _aps(a: Dictionary, p: Vector3, vel: Vector3, charges := 4, ready_info := true) -> String:
	return MissileDefence.aps_verdict(a, CENTRE, FACING, HULL, p, vel, charges, ready_info)


func test_active_protection_fires_on_what_is_about_to_hit_and_nothing_else() -> void:
	var head_on := Vector3(0, 1.4, -9)
	var inbound := Vector3(0, 0, 60)
	eq(_aps(TROPHY, head_on, inbound), "fire", "a rocket head on, a charge ready")
	eq(_aps(TROPHY, Vector3(0, 1.4, -30), inbound), "", "still thirty metres out: not yet")
	eq(_aps(TROPHY, head_on, -inbound), "", "going away")
	eq(_aps(TROPHY, Vector3(7, 1.4, -6), inbound), "", "passing seven metres wide of the hull")
	eq(_aps(TROPHY, head_on, Vector3.ZERO), "", "lying still (a dud)")


func test_active_protection_runs_out_and_needs_a_moment_between_charges() -> void:
	var head_on := Vector3(0, 1.4, -9)
	var inbound := Vector3(0, 0, 60)
	eq(_aps(TROPHY, head_on, inbound, 4, false), "reload", "the second rocket of a volley, the last charge just gone")
	eq(_aps(TROPHY, head_on, inbound, 0, true), "empty", "no charges left")
	eq(_aps(TROPHY, Vector3(0, 1.4, -2.5), inbound, 4, true), "close", "already on the armour")


func test_each_system_has_its_blind_side() -> void:
	var behind := Vector3(0, 1.4, 9)
	var from_behind := Vector3(0, 0, -60)
	eq(_aps(TROPHY, behind, from_behind), "fire", "the Slammer's covers its back")
	eq(_aps(AFGHANIT, behind, from_behind), "arc", "the Angara's doesn't")
	eq(_aps(AFGHANIT, Vector3(8, 1.4, -4), Vector3(-60, 0, 30)), "fire", "but it covers its front quarter")
	# a guided missile coming down on the roof at some twenty degrees, as they do
	var above := CENTRE + Vector3(0, 3.3, -9.4)
	var diving := (CENTRE - above).normalized() * 48.0
	eq(_aps(TROPHY, above, diving), "fire", "the Slammer's meets a diving missile")
	eq(_aps(AFGHANIT, above, diving), "top", "the Angara's can't")
	# a salvo: of three rockets a tenth of a second apart, one charge answers one
	var stopped := 0
	var ready_at := 0.0
	for i in 3:
		var t := i * 0.1
		if _aps(TROPHY, Vector3(0, 1.4, -9), Vector3(0, 0, 60), 4 - stopped, t >= ready_at) == "fire":
			stopped += 1
			ready_at = t + float(TROPHY.cd)
	eq(stopped, 1, "a volley of three: one stopped, two through")


func test_a_gun_truck_takes_what_is_coming_into_its_dome() -> void:
	var at := Vector3(0, 3, 0)
	var r := 60.0
	var falling := Vector3(0, -20, 20)
	check(MissileDefence.cram_wants(at, r, "arty", Vector3(10, 30, -30), falling, Vector3(12, 0, 8)), "a shell that will land beside it")
	check(not MissileDefence.cram_wants(at, r, "arty", Vector3(10, 45, -30), falling, Vector3(0, 0, 140)), "not one passing over to land 140 m beyond")
	check(not MissileDefence.cram_wants(at, r, "mortar", Vector3(10, 60, -90), falling, Vector3(12, 0, 8)), "nor one still outside the dome")
	check(not MissileDefence.cram_wants(at, r, "mortar", Vector3(2, 6, 2), falling, Vector3(2, 0, 3)), "nor one it can't depress onto, right overhead")
	check(MissileDefence.cram_wants(at, r, "rocket", Vector3(0, 2, -40), Vector3(0, 0, 60), Vector3.ZERO), "a rocket flying at it")
	check(not MissileDefence.cram_wants(at, r, "rocket", Vector3(0, 2, -40), Vector3(0, 0, -60), Vector3.ZERO), "not one flying away")
	check(MissileDefence.cram_wants(at, r, "atgm", Vector3(30, 8, -40), Vector3(-40, 0, 5), Vector3(-20, 1, -30)), "a missile crossing to a tank inside the dome")
	# the most urgent first: the shell with least of its flight left
	check(MissileDefence.cram_eta("arty", Vector3.ZERO, falling, Vector3.ZERO, 5.0, 6.0) < MissileDefence.cram_eta("arty", Vector3.ZERO, falling, Vector3.ZERO, 2.0, 6.0), "the shell about to land is the more urgent")
	for kind: String in ["mortar_smoke", "mortar_illum", "ac105", "bomb", "sam", "frag"]:
		check(not (kind in MissileDefence.CRAM_KINDS), "%s is nothing a gun truck fires at" % kind)
	for kind: String in MissileDefence.SHELL_KINDS + ["bomb", "sam"]:
		check(not (kind in MissileDefence.APS_KINDS), "%s is nothing active protection can stop" % kind)


func test_the_roster_gives_the_top_tanks_protection_and_each_side_a_gun_truck() -> void:
	var guns := [0, 0]
	var tanks := [0, 0]
	for k: String in Defs.VEHICLES:
		var d: Dictionary = Defs.VEHICLES[k]
		if d.has("cram"):
			if String(d.base) != "boat":  # (a warship's close-in guns guard her, not a position ashore)
				guns[int(d.team)] += 1
			var c: Dictionary = d.cram
			check(float(c.r) >= 40.0 and float(c.r) <= 90.0, "%s guards a position, not the map (%d m)" % [k, int(c.r)])
			check(float(c.p) > 0.3 and float(c.p) < 0.95, "%s misses now and then" % k)
			check(int(c.n) >= 10 and int(c.n) <= 60, "%s's drums run down" % k)
			check(Defs.unlocked_by(int(d.team), k) != "", "%s comes with a step of the doctrine tree" % k)
			check(Defs.WEAPONS.has(String(d.mg)), "%s has its cannon" % k)
		if d.has("aps"):
			tanks[int(d.team)] += 1
			var a: Dictionary = d.aps
			eq(String(d.base), "tank", "%s is a tank" % k)
			eq(int(d.tier), 3, "%s is a top-tier tank" % k)
			check(int(a.n) >= 2 and int(a.n) <= 6, "%s has a handful of charges" % k)
			check(float(a.cd) >= 0.5, "%s needs a moment between them" % k)
	for team in 2:
		check(guns[team] == 1, "side %d has a gun truck (%d)" % [team, guns[team]])
		check(tanks[team] >= 1, "side %d has a tank with active protection" % team)
