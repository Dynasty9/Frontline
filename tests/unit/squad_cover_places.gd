extends UnitTest
## A place behind cover is the one the plain search (every anchor of everything
## near, asked everything, for each man) would pick, for a squad forming up and
## for one man, and what's found for the squad's first man serves the others.

const KINDS: Array[String] = ["low_wall", "tall_wall", "crates", "car", "hesco", "sandbags", "house_wall", "concrete_wall", "rubble"]


func test_every_man_gets_the_place_the_plain_search_finds() -> void:
	var w := World.new()
	w.has_view = false
	w.nav = Nav.new()
	w.terrain = TerrainMap.new(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for i in 90:
		_put_up(w, rng, i)
	var behind_cover := 0
	var none := 0
	for k in 120:
		var c := Vector3(rng.randf_range(-40, 40), 0, rng.randf_range(-40, 40))
		if k % 4 == 0:
			c = c.round()
		var face := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) if k % 3 else Vector3.FORWARD
		var threat := c + face * 40.0
		var radius := 6.5 if k % 2 else 5.5
		var taken := []
		var mine := {}
		var plain := {}
		for i in 12:
			var p := c + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * minf(4.5, sqrt(float(i)) * 1.5)
			var got := Cover.best_near(w, p, radius * 2.0, threat, taken, c, radius, mine)
			var want := _plain(w, p, radius * 2.0, threat, taken, c, radius, plain)
			check(got == want, "Man %d of the squad at %s: %s, not %s" % [i, c, got, want])
			if got.is_empty():
				none += 1
				taken.append(p)
			else:
				behind_cover += 1
				taken.append(got[0])
			var alone := Cover.best_near(w, p, 6.0, threat, taken)
			check(alone == _plain(w, p, 6.0, threat, taken), "One man by himself at %s" % p)
	check(behind_cover > 300, "Most squads must have cover to choose from (%d)" % behind_cover)
	check(none > 0, "Some must have none")
	for st: Structure in w.structures.duplicate():
		w.despawn(st)
	await get_tree().process_frame
	w._exit_tree()
	w.free()


## The squad's one look round (Cover._round_squad) goes by this.
func test_no_kind_has_an_anchor_far_outside_its_own_radius() -> void:
	var w := World.new()
	w.has_view = false
	w.nav = Nav.new()
	w.terrain = TerrainMap.new(w)
	var with_anchors := 0
	var kinds: Array = (StructureKind as GDScript).get_script_constant_map().values()
	for kind: String in kinds:
		# (walls and the like come in any size, the rest in their own)
		var sizes: Array[Vector3] = [Vector3.ONE]
		if kind in KINDS:
			sizes.append_array([Vector3(7, 2.6, 0.5), Vector3(0.6, 1.0, 0.6), Vector3(16, 3, 12)])
		for variant in 8:
			for size in sizes:
				var st := Structure.new()
				st.world = w
				st.skind = kind
				st.variant = variant
				st.size = size
				st.yaw = 0.4
				st.built = true
				st.on_spawned()
				Cover.build(st)
				with_anchors += int(not st.anc_p.is_empty())
				var out := -INF
				for q in st.anc_p:
					out = maxf(out, Defs.flat(q - st.position).length() - st.radius)
				check(out <= Cover.ANCHOR_OUT, "%s %d of %s: an anchor %.2f m outside its radius" % [kind, variant, size, out])
				st.free()
	check(with_anchors > 200, "Most kinds have anchors (%d)" % with_anchors)
	w._exit_tree()
	w.free()


## The search as it was: the reference.
func _plain(w: World, p: Vector3, r: float, from: Vector3, taken: Array, group_center := Vector3.INF, group_radius := 0.0, search: Dictionary = {}) -> Array:
	var best := []
	var bs := -1e9
	for st: Structure in w.structures_near(p, r + 2.0):
		if not st.provides_cover():
			continue
		for i in st.anc_p.size():
			var m := Cover.anchor_mat(st, i)
			var q := st.anc_p[i]
			var d := Defs.flat(q - p).length()
			if d > r or (group_center != Vector3.INF and not w.terrain.group_spot_cached(q, group_center, group_radius, st.anc_n[i], search)):
				continue
			var to := Defs.flat(from - q)
			if to.length() < 0.5 or st.anc_n[i].dot(to.normalized()) < 0.3:
				continue
			var k := st.anc_k[i]
			var worth: float = [3.5, 5.0, 6.5, 7.0][m]
			var sc := worth - d * 0.6 + (2.5 if st.skind == StructureKind.TRENCH else 0.0)
			if k == Cover.SHELTER:
				sc -= 1.5
			elif k == Cover.STACK:
				sc -= 2.5
			elif k == Cover.OVER and Cover.stance(st.anc_h[i]) == Cover.PRONE:
				sc -= 0.5
			for occupied in w.terrain.occupied_count(q, 1.15, taken, search):
				sc -= 100.0 if group_center != Vector3.INF else 6.0
			if sc > bs:
				bs = sc
				best = [q, sc, {"n": st.anc_n[i], "h": st.anc_h[i], "k": k, "mat": m, "eid": st.eid}]
	return best


func _put_up(w: World, rng: RandomNumberGenerator, i: int) -> void:
	var st := Structure.new()
	st.world = w
	st.eid = i + 1
	st.skind = KINDS[i % KINDS.size()]
	st.variant = i % 4
	st.built = i % 13 != 0
	st.size = Vector3(rng.randf_range(1.5, 9.0), rng.randf_range(0.5, 2.6), rng.randf_range(0.4, 2.0))
	st.position = Vector3(rng.randf_range(-45, 45), 0, rng.randf_range(-45, 45))
	if i % 3 == 0:
		st.position = st.position.round()  # (square to the squad: places that score the same)
	else:
		st.yaw = rng.randf() * TAU
	st.radius = Vector2(st.size.x, st.size.z).length() * 0.5 + 0.5
	st._define_parts()
	st._compute_cover_pts()
	w._register(st)
	w.add_child(st)
	w._shash_add(st)
