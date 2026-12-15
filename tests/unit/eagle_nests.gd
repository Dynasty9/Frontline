extends UnitTest
## Bald eagles and the stick nests they keep on country power poles: where
## the nests go, where a bird sits on one, and the bird's place among the
## wildlife's tables and in the bird shader.


func test_nests_are_built_only_out_in_the_country() -> void:
	var town := Vector3(10, 0, -5)
	var villages := [{"c": Vector3(0, 0, 300), "d": Vector3.FORWARD}]
	var nests: Array[Vector3] = []
	var near_town := 0
	for x in range(-500, 501, 7):
		for z in [-420.0, -60.0, 0.0, 290.0]:
			var p := Vector3(x, 0.0, z)
			if TownGen.nest_pole(p, nests, town, villages):
				if Defs.flat(p - town).length() < TownGen.NEST_FROM_TOWN:
					near_town += 1
	check(not nests.is_empty(), "Some country poles carry a nest")
	eq(near_town, 0, "None stands near the town")
	check(nests.size() <= TownGen.NEST_MOST, "Only a few on a map (%d)" % nests.size())
	for i in nests.size():
		check(Defs.flat(nests[i] - (villages[0].c as Vector3)).length() >= TownGen.NEST_FROM_VILLAGE, "None by a village")
		for j in range(i + 1, nests.size()):
			check(Defs.flat(nests[i] - nests[j]).length() >= TownGen.NEST_APART, "No two within sight of each other")
	# (decided from where a pole stands, not from the map's random numbers)
	var again: Array[Vector3] = []
	for p: Vector3 in nests:
		check(TownGen.nest_pole(p, again, town, villages), "The same pole gets its nest every time")


func test_a_bird_sits_in_the_nest_on_its_pole() -> void:
	var decor := [["pole", Vector3(40, 3, 80), 0.6, BuildingNest.ON_POLE], ["pole", Vector3(80, 3, 80), 0.6, null], ["lamp", Vector3(0, 0, 0), 0.0, BuildingNest.ON_POLE]]
	var ns := WildlifeNests.new(decor)
	eq(ns.nests.size(), 1, "Only the pole marked with a nest has one")
	var n: WildlifeNests.Nest = ns.nests[0]
	for side: float in [1.0, -1.0]:
		var at := BuildingNest.perch(n.pole, n.yaw, side)
		var off := at.origin - n.pole
		check(absf(off.y - BuildingNest.CUP.y) < 0.1, "It stands in the nest's cup on top of the crossarm (%.2f m up)" % off.y)
		var out := Vector2(off.x, off.z).length()
		check(out > 0.2 and out < BuildingNest.R * 0.7, "Beside the pole's top, inside the rim (%.2f m out)" % out)
		var line := Basis(Vector3.UP, n.yaw).x
		check(absf((at.basis * Vector3.FORWARD).dot(line)) > 0.99, "Facing along the line")


func test_the_bald_eagle_has_its_place_among_the_birds() -> void:
	var kinds := Wildlife.BALD_EAGLE + 1
	eq(Wildlife.SOAR_SIZE.size(), kinds, "A size for every bird")
	eq(Wildlife.FEATHER.size(), kinds, "And feathers to shed")
	check(Wildlife.BIRD_SHADER.contains("PAL[%d]" % (kinds * 6)) and Wildlife.BIRD_SHADER.contains("0, %d);" % Wildlife.BALD_EAGLE), "And a row in the bird shader's palette")
	check(Wildlife.BIRD_SHADER.contains("species >= 12 && species <= 14"), "It's no wader: its legs and neck aren't folded like a heron's")
	check(float(Wildlife.BALD_EAGLE) / Wildlife.BIRD_ROWS < 1.0, "Its row fits the palette's rows")


## A nest is baked into its chunk like the rest of the scenery: every part of
## it joins the bake without being read back from the renderer (a stall the
## hitch guard counts), and its loose sticks go in the fine detail that fades.
func test_a_nest_bakes_without_reading_back_from_the_renderer() -> void:
	var coarse := Mats.Bake.new()
	var fine := Mats.Bake.new()
	var at := Transform3D(Basis.IDENTITY, Vector3(5, 0, 5))
	var before := MeshArrays.readbacks
	BuildingNest.nest(BuildingKit.baked(coarse, null, at), BuildingKit.baked(fine, null, at), Vector3(40, 3, 80))
	var a := Node3D.new()
	var b := Node3D.new()
	add_child(a)
	add_child(b)
	coarse.commit(a)
	fine.commit(b)
	eq(MeshArrays.readbacks, before, "Nothing read back from the renderer")
	check(a.get_child_count() > 0 and b.get_child_count() > 0, "The heap in the chunk, the loose sticks in its fine detail")
	a.free()
	b.free()


## Put off its nest, a bald eagle is slow to get going: it drops off the edge
## first, gathers way with heavy beats, and only then climbs away like any
## soaring bird.
func test_an_eagle_off_its_nest_drops_then_climbs_away_slowly() -> void:
	var wl := Wildlife.new()
	var mat := StandardMaterial3D.new()
	var box := BoxMesh.new()
	for k in Wildlife.PERCH_M + 1:
		wl._b.append(Wildlife.Batch.new([box], [mat], 4, 1.0))
	var s := Wildlife.Soarer.new()
	wl._soarers = [s]
	var nest := Vector3(0.0, 9.0, 0.0)
	wl.launch_eagle(nest, Vector3(60.0, 0.0, 0.0))
	check(s.on and s.kind == Wildlife.BALD_EAGLE, "A bald eagle goes up")
	eq(s.p, nest, "From its nest")
	var low := nest.y
	for i in 5:
		wl._soar(s, 0.1)
		low = minf(low, s.p.y)
	check(low < nest.y - 0.3, "It drops off the edge first (%.2f m)" % (nest.y - low))
	var at1 := s.p
	var off1 := Vector2(at1.x - nest.x, at1.z - nest.z).length()
	check(off1 < 3.0, "Barely under way in its first half second (%.1f m)" % off1)
	check(s.flap > 0.0, "Beating its wings")
	for i in 55:
		wl._soar(s, 0.1)
	check(s.p.y > nest.y + 2.0, "Climbing away in six seconds (%.1f m up)" % (s.p.y - nest.y))
	check(s.heave >= 1.0, "And under way")
	for b: Wildlife.Batch in wl._b:
		for m: MultiMeshInstance3D in b.mi:
			m.free()
	wl.free()
