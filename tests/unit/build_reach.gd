extends UnitTest
## A building's place is checked against the FOBs, HQs and towns, not against
## every tree and wall on the map: the AI's engineers ask it a few times in one
## tick, and a player's placement outline every frame.

const KINDS: Array[String] = [StructureKind.FOB, StructureKind.DEPOT, StructureKind.TOWN, StructureKind.BARRACKS, StructureKind.TREE]


## The answers over random ground are those of a walk over every structure,
## through captures, wrecks, sites half built and bases lost.
func test_a_spot_is_judged_as_a_walk_over_everything_would() -> void:
	var w := World.new()
	w.has_view = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var all: Array[Structure] = []
	for i in 60:
		all.append(_add(w, KINDS[rng.randi() % KINDS.size()], rng))
	var in_reach := 0
	var refused := 0
	for round_i in 40:
		# (one changes hands or state each round, and now and then one goes)
		var st: Structure = all[rng.randi() % all.size()]
		match rng.randi() % 4:
			0:
				st.team = rng.randi_range(-1, 1)
			1:
				st.built = not st.built
			2:
				st.wrecked = not st.wrecked
			3:
				all.erase(st)
				w.despawn(st)
				all.append(_add(w, KINDS[rng.randi() % KINDS.size()], rng))
		for i in 25:
			var p := _spot(rng)
			for team in 2:
				var reach := BuildSites._fob_reach_error(w, team, p) == ""
				check(reach == _reach(w, team, p), "Reach of a working FOB must match the walk over everything")
				var fob := BuildSites._fob_spot_error(w, team, p)
				check(fob == _fob_spot(w, team, p), "A new FOB's spot must match the walk over everything")
				in_reach += int(reach)
				refused += int(fob != "")
	check(in_reach > 50 and in_reach < 1950, "The spots must be a mix of in and out of reach (%d of 2000)" % in_reach)
	check(refused > 50 and refused < 1950, "The FOB spots must be a mix of good and bad (%d of 2000)" % refused)
	await _done(w)


## With everything but the FOBs and towns out of sight the answer is the same:
## the scenery isn't looked at.
func test_the_scenery_is_not_walked() -> void:
	var w := World.new()
	w.has_view = false
	var rng := RandomNumberGenerator.new()
	var fob := _add(w, StructureKind.FOB, rng)
	fob.team = 0
	fob.built = true
	fob.wrecked = false
	fob.position = Vector3.ZERO
	w.structures.clear()
	check(BuildSites._fob_reach_error(w, 0, Vector3(10, 0, 0)) == "", "A spot by our FOB must be in its reach")
	check(BuildSites._fob_reach_error(w, 1, Vector3(10, 0, 0)) != "", "The enemy can't build from our FOB")
	check(BuildSites._fob_spot_error(w, 0, Vector3(1, 0, 0)).begins_with("Too close"), "FOBs must keep their distance")
	check(BuildSites._fob_spot_error(w, 0, Vector3(Defs.FOB_EXPAND_RADIUS - 1.0, 0, 0)) == "", "A new FOB may go up near one of ours")
	w.structures.append(fob)
	await _done(w)


func _done(w: World) -> void:
	await get_tree().process_frame
	w._exit_tree()
	w.free()


func _spot(rng: RandomNumberGenerator) -> Vector3:
	return Vector3(rng.randf_range(-400, 400), 0, rng.randf_range(-400, 400))


func _add(w: World, kind: String, rng: RandomNumberGenerator) -> Structure:
	var st := Structure.new()
	st.skind = kind
	st.team = rng.randi_range(-1, 1)
	st.eid = w.next_eid
	w.next_eid += 1
	st.world = w
	st.built = rng.randf() < 0.8
	st.wrecked = rng.randf() < 0.2
	st.position = _spot(rng)
	add_child(st)
	w._register(st)
	return st


func _reach(w: World, team: int, p: Vector3) -> bool:
	for st in w.structures:
		if st.skind == StructureKind.FOB and st.team == team and st.built and not st.wrecked and Defs.flat(st.position - p).length() < Defs.BUILD_RADIUS:
			return true
	return false


func _fob_spot(w: World, team: int, p: Vector3) -> String:
	var ours := false
	for st in w.structures:
		var d := Defs.flat(st.position - p).length()
		if st.skind == StructureKind.FOB and d < Defs.FOB_MIN_SPACING:
			return "Too close to another FOB."
		if st.skind in [StructureKind.FOB, StructureKind.DEPOT, StructureKind.TOWN] and st.team == team and st.built and d < Defs.FOB_EXPAND_RADIUS:
			ours = true
	return "" if ours else "A new FOB must be within %d m of one of yours, or of a town you hold." % int(Defs.FOB_EXPAND_RADIUS)
