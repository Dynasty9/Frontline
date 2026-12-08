extends UnitTest
## The bridges (BridgeModels): every kind builds real geometry, keeps its
## road clear for what crosses it, and holds what it should: a road bridge
## takes vehicles, a footbridge only men.


## A bridge of `variant` as long as a lane's over the river, built as nodes.
func _build(variant: int, L := 32.0) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + variant
	BridgeModels.build(BuildingKit.nodes(root, rng), variant, BridgeModels.HALF_WIDTH[variant] * 2.0, L, rng)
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
		for L: float in [22.0, 34.0, 48.0]:
			var root := _build(v, L)
			var what := "%s %.0f m" % [BridgeModels.KINDS[v], L]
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
		var L := 32.0
		var root := _build(v, L)
		var half: float = 0.5 if BridgeModels.is_foot(v) else 1.3
		var lane := AABB(Vector3(-half, 0.12, -L * 0.5 + 1.0), Vector3(half * 2.0, 2.6 if BridgeModels.is_foot(v) else 3.6, L - 2.0))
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
		var L := 32.0
		var root := _build(v, L)
		for z: float in [-L * 0.5 + 0.6, 0.0, L * 0.5 - 0.6]:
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
