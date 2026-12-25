extends UnitTest
## A radio mast's guys are made fast to something: the roof it stands by, or
## the ground where they reach past that roof. (The base's anchor blocks hung
## in the air beside it, bright in the sun, with black squares of shade under
## them.)


## The boxes of the anchors (small parts low on the mast's guys) built by a
## mast with these arguments.
func _anchor_boxes(roof: float) -> Array[AABB]:
	var root := Node3D.new()
	add_child(root)
	var kit := BuildingKit.nodes(root)
	BuildingFittings.mast(kit, Vector3(-1.8, 0, -1.8), 9.0, 3, PI * 0.25, Color.GRAY, 0.42, 2.4, [0.5, 0.9], roof)
	var out: Array[AABB] = []
	for child: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		var box := part.transform * part.mesh.get_aabb()
		var middle := box.get_center()
		var out_from_mast := Vector2(middle.x + 1.8, middle.z + 1.8).length()
		if absf(out_from_mast - 9.0 * 0.42) < 0.2 and box.size.y < 0.6:
			out.append(box)
	root.free()
	return out


func test_no_anchor_of_a_mast_by_a_small_roof_hangs_in_the_air() -> void:
	var boxes := _anchor_boxes(1.7)
	eq(boxes.size(), 6, "anchors, three for each of two levels")
	var on_roof := 0
	for box: AABB in boxes:
		var middle := box.get_center()
		if maxf(absf(middle.x), absf(middle.z)) < 1.75:
			on_roof += 1
			check(absf(box.position.y - 2.4) < 0.15, "one over the roof sits on it: %s" % box)
		else:
			check(box.position.y < 0.0, "one past the roof is driven into the ground: %s" % box)
	eq(on_roof, 2, "anchors on the roof (one side, both levels)")


func test_a_mast_on_a_wide_roof_keeps_all_its_anchors_there() -> void:
	for box: AABB in _anchor_boxes(INF):
		check(absf(box.position.y - 2.4) < 0.15, "on the roof: %s" % box)
