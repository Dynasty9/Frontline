extends UnitTest
## The bridges (BridgeModels): every kind builds real geometry, keeps its
## road clear for what crosses it, and holds what it should: a road bridge
## takes vehicles, a footbridge only men.


## A bridge of `variant` as long as a lane's over the river, built as nodes.
func _build(variant: int, span := 32.0) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + variant
	BridgeModels.build(BuildingKit.nodes(root, rng), variant, BridgeModels.HALF_WIDTH[variant] * 2.0, span, rng)
	return root


func test_every_kind_has_its_name_and_width() -> void:
	eq(BridgeModels.KINDS.size(), BridgeModels.HALF_WIDTH.size(), "a width for every kind")
	for v in BridgeModels.KINDS.size():
		eq(BridgeModels.variant_of(BridgeModels.KINDS[v]), v, "%s round trips" % BridgeModels.KINDS[v])
	eq(BridgeModels.variant_of("something else"), BridgeModels.GIRDER, "an unknown kind is a concrete bridge")
	for v in range(BridgeModels.ARCH, BridgeModels.KINDS.size()):
		if BridgeModels.is_foot(v):
			check(BridgeModels.HALF_WIDTH[v] < 1.6, "%s is a path, not a road" % BridgeModels.KINDS[v])
		else:
			# (a tank is 3.7 m across: a lane bridge has to take one)
			check(BridgeModels.HALF_WIDTH[v] >= 3.2, "%s takes a tank" % BridgeModels.KINDS[v])


func test_every_kind_builds() -> void:
	for v in range(BridgeModels.ARCH, BridgeModels.KINDS.size()):
		for span: float in [22.0, 34.0, 48.0]:
			var root := _build(v, span)
			var what := "%s %.0f m" % [BridgeModels.KINDS[v], span]
			var count := 0
			for child in root.get_children():
				var mi := child as MeshInstance3D
				if mi == null:
					continue
				count += 1
				check(mi.mesh != null and mi.mesh.get_aabb().size.is_finite(), what + ": a part without finite geometry")
				check(mi.transform.origin.is_finite() and mi.transform.basis.determinant() != 0.0, what + ": a part placed badly")
			check(count > 20, what + ": built (%d parts)" % count)
			root.free()


## Nothing stands in the way along the middle of the deck, from the road up
## to the height of a lorry's cab (a truss's bracing is overhead, higher).
func test_the_way_over_is_clear() -> void:
	for v in range(BridgeModels.ARCH, BridgeModels.KINDS.size()):
		var span := 32.0
		var root := _build(v, span)
		var half: float = 0.5 if BridgeModels.is_foot(v) else 1.3
		var lane := AABB(Vector3(-half, 0.12, -span * 0.5 + 1.0), Vector3(half * 2.0, 2.6 if BridgeModels.is_foot(v) else 3.6, span - 2.0))
		for child in root.get_children():
			var mi := child as MeshInstance3D
			if mi != null and mi.mesh != null:
				var box: AABB = mi.transform * mi.mesh.get_aabb()
				check(not box.intersects(lane), "%s: nothing in the way over it (a part at %s)" % [BridgeModels.KINDS[v], box])
		root.free()


## Each deck reaches the banks: something of the bridge at the road's level
## at both ends and in the middle of the span.
func test_the_deck_runs_bank_to_bank() -> void:
	for v in range(BridgeModels.ARCH, BridgeModels.KINDS.size()):
		var span := 32.0
		var root := _build(v, span)
		for z: float in [-span * 0.5 + 0.6, 0.0, span * 0.5 - 0.6]:
			var under := false
			var probe := AABB(Vector3(-0.1, -0.2, z - 0.1), Vector3(0.2, 0.2, 0.2))
			for child in root.get_children():
				var mi := child as MeshInstance3D
				if mi != null and mi.mesh != null and (mi.transform * mi.mesh.get_aabb()).intersects(probe):
					under = true
					break
			check(under, "%s: a deck under the road at z %.1f" % [BridgeModels.KINDS[v], z])
		root.free()


## A road bridge's deck takes vehicles; a footbridge's keeps them off (men
## cross it as on any bridge).
func test_footbridges_keep_vehicles_off() -> void:
	for v in BridgeModels.KINDS.size():
		var st := Structure.new()
		st.skind = "bridge"
		st.variant = v
		st.size = Vector3(BridgeModels.HALF_WIDTH[v] * 2.0, 0, 30.0)
		st._define_parts()
		var deck: Dictionary = st.parts[0]
		eq(deck.nav, Nav.FREE, "%s: men walk its deck" % BridgeModels.KINDS[v])
		eq(deck.veh, Nav.SOLID if BridgeModels.is_foot(v) else Nav.FREE, "%s: vehicles %s" % [BridgeModels.KINDS[v], "kept off" if BridgeModels.is_foot(v) else "drive over"])
		st.free()


## A bridge `variant` 30 m long, as a Structure off the map (no world): its
## parts, and its model as it stands (`wrecked`, or not `built` and `progress`
## of the way across).
func _bridge(variant: int, wrecked: bool, built := true, progress := 1.0) -> Structure:
	var st := Structure.new()
	st.skind = "bridge"
	st.variant = variant
	st.size = Vector3(BridgeModels.HALF_WIDTH[variant] * 2.0, 0, 30.0)
	st.wrecked = wrecked
	st.built = built
	st.progress = progress
	st.eid = 7
	st._define_parts()
	st._build_model()
	return st


## At how many points along the road's middle line from z0 to z1 (every half
## metre) there's something of the model at the road's level: a ray down
## through each against its triangles (its meshes are merged, so the geometry
## itself is looked at; the fallen spans and the wreckage lie lower, in the
## river).
func _at_deck(st: Structure, z0: float, z1: float) -> int:
	var tris := PackedVector3Array()
	for child in st.model.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := mi.transform
		var up := mi.get_parent()
		while up != st.model and up is Node3D:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		for q in mi.mesh.get_faces():
			tris.append(xf * q)
	var n := 0
	var z := z0
	while z <= z1:
		for i in range(0, tris.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0, 0.15, z), Vector3.DOWN, tris[i], tris[i + 1], tris[i + 2])
			if hit != null and (hit as Vector3).y > -0.3:
				n += 1
				break
		z += 0.5
	return n


## Brought down, a bridge's middle is gone - from its parts (nothing to stand
## on or shelter behind there) and from its model (the spans that held it lie
## in the river) - and a stub stands out from each bank.
func test_a_fallen_bridge_has_a_gap_in_the_middle() -> void:
	for v in BridgeModels.KINDS.size():
		if v == BridgeModels.QUAY:
			continue
		var what: String = BridgeModels.KINDS[v]
		var st := _bridge(v, true)
		var gap := 30.0 * BridgeModels.GAP
		check(not st.parts.is_empty(), what + ": the stubs are still there to stand on")
		for p: Dictionary in st.parts:
			var z0: float = p.p.z - p.s.z * 0.5
			var z1: float = p.p.z + p.s.z * 0.5
			check(z1 <= -gap + 0.01 or z0 >= gap - 0.01, "%s: a part over the gap (%.1f to %.1f)" % [what, z0, z1])
		eq(_at_deck(st, -gap + 2.0, gap - 2.0), 0, what + ": nothing of the deck across the gap")
		check(_at_deck(st, -14.0, -12.0) > 0 and _at_deck(st, 12.0, 14.0) > 0, what + ": the stubs are drawn")
		st.free()
		var whole := _bridge(v, false)
		check(_at_deck(whole, -2.0, 2.0) > 0, what + ": a standing one has its deck in the middle")
		whole.free()


## A bridge going up has nothing to walk on until it's across, and its model
## is out from the near bank (-z) only as far as the work has got.
func test_a_bridge_going_up_reaches_out_from_one_bank() -> void:
	for v: int in [BridgeModels.BAILEY, BridgeModels.PONTOON]:
		var st := _bridge(v, false, false, 0.5)
		eq(st.parts.size(), 0, "%s: nothing to stand on yet" % BridgeModels.KINDS[v])
		check(_at_deck(st, -12.0, -8.0) > 0, "%s: out from the near bank" % BridgeModels.KINDS[v])
		eq(_at_deck(st, 4.0, 14.0), 0, "%s: not yet past half way" % BridgeModels.KINDS[v])
		st.free()


## Hit points, mending and names for every kind; a quay can't be brought down.
func test_every_kind_can_be_brought_down_and_mended() -> void:
	for v in BridgeModels.KINDS.size():
		check(BridgeModels.hp_of(v) > 0.0, BridgeModels.KINDS[v] + ": has hit points")
		check(BridgeModels.repair_time(v, 30.0) > 10.0, BridgeModels.KINDS[v] + ": takes a while to mend")
		check(BridgeModels.title(v) != "", BridgeModels.KINDS[v] + ": has a name")
	check(BridgeModels.hp_of(BridgeModels.SUSPENSION) < BridgeModels.hp_of(BridgeModels.ARCH), "a rope bridge goes before a stone one")


## Charges take longer to lay the more the bridge takes to bring down, and
## longest in stone.
func test_charges_take_longer_on_stronger_bridges() -> void:
	var rope := BridgeModels.charge_time(BridgeModels.SUSPENSION)
	var road := BridgeModels.charge_time(BridgeModels.GIRDER)
	var stone := BridgeModels.charge_time(BridgeModels.ARCH)
	check(rope < road and road < stone, "rope %.0f < road %.0f < stone %.0f engineer-seconds" % [rope, road, stone])
	# (a team of three engineers, each twice as quick as a rifleman)
	check(road / 6.0 > 20.0 and road / 6.0 < 40.0, "three engineers rig a road bridge in about half a minute (%.0f s)" % (road / 6.0))


## Over the banks the ground comes up to the road's level: the deck lies on
## top of it there all the way out to its ends, not under the grass.
func test_the_deck_lies_over_the_banks() -> void:
	for v in range(BridgeModels.ARCH, BridgeModels.KINDS.size()):
		var span := 32.0
		var root := _build(v, span)
		for step in 9:
			for side: float in [-1.0, 1.0]:
				var z := side * (span * 0.5 - 0.7 - step * 0.6)
				# (men and wheels are drawn at WaterMap.deck_y, 0.06)
				var stretch := AABB(Vector3(-0.1, -0.3, z - 0.2), Vector3(0.2, 0.4, 0.4))
				var top := -1.0
				for child in root.get_children():
					var mi := child as MeshInstance3D
					if mi != null and mi.mesh != null:
						var box: AABB = mi.transform * mi.mesh.get_aabb()
						if box.intersects(stretch):
							top = maxf(top, box.end.y)
				check(top >= 0.03 and top < 0.12, "%s: the deck's top at z %.1f is %.3f" % [BridgeModels.KINDS[v], z, top])
		root.free()
