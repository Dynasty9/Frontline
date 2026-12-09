extends UnitTest
## Nothing the game builds goes without levels of detail (ModelLod): every
## vehicle, parked car, wreck and building kind is built as the battle builds
## it, and no more than BARE_MAX of its triangles may lack one (lighter versions
## of their own, a distance they stop being drawn at, or a distant stand-in).
## A kind that doesn't manage that yet is in KNOWN with the share it has, and
## may only get better: a new model, or a worse one, fails here.

const BARE_MAX := 0.05

## The kinds still drawn mostly without levels of detail, and the share of
## their triangles that is (December 2026): the player-built fortifications,
## which don't go into the merged scenery blocks. Lower a share as one gets
## better, and take a kind off once it's under BARE_MAX.
const KNOWN := {
	"bld/fob": 0.94,
	"bld/helipad": 0.13,
	"bld/sandbags": 1.0,
	"bld/hesco": 0.84,
	"bld/barricade": 0.72,
	"bld/trench": 0.92,
	"bld/wire": 0.99,
	"bld/camo_net": 0.65,
	"bld/ammo_cache": 0.31,
	"bld/mg_nest": 0.93,
	"bld/hmg_nest": 0.93,
	"bld/mortar_pit": 0.86,
	"bld/bunker": 0.16,
	"bld/at_post": 0.95,
	"bld/watchtower": 0.36,
	"bld/tunnel": 0.07,
}


## [kind, model root] for everything the check covers, built one at a time.
func _check(kind: String, root: Node3D, seen: Dictionary) -> void:
	add_child(root)
	var counts := ModelLod.bare(root)
	root.free()
	var all := int(counts[0])
	if all == 0:
		return
	var share := float(counts[1]) / float(all)
	seen[kind] = share
	var cap: float = KNOWN.get(kind, BARE_MAX)
	check(share <= cap + 0.005, "%s: %d of %d triangles have no level of detail (%.0f%%, at most %.0f%%)" % [kind, counts[1], all, share * 100.0, cap * 100.0])


func test_every_vehicle_car_and_wreck_has_levels_of_detail() -> void:
	var seen := {}
	for kind in VehicleModels.family_keys():
		_check("veh/" + kind, VehicleModels.build(kind, 0, 3).root, seen)
	for v in 5:
		_check("car/%d" % v, VehicleModels.build_car(v, Color(0.36, 0.16, 0.12)).root, seen)
	for kind in ["tank", "truck"]:
		_check("wreck/" + kind, VehicleModels.build(kind, 0, 3, true).root, seen)
	check(seen.size() > 50, "the whole roster was built (%d)" % seen.size())


func test_every_building_kind_has_levels_of_detail() -> void:
	var seen := {}
	for kind: String in Defs.BUILDINGS:
		_check("bld/" + kind, Structure.preview_model(kind, 0), seen)
	for kind: String in KNOWN:
		if seen.has(kind):
			check(float(seen[kind]) > BARE_MAX, "%s has levels of detail now (%.0f%% without): take it off KNOWN" % [kind, float(seen[kind]) * 100.0])


func test_the_audit_counts_cover() -> void:
	var root := Node3D.new()
	add_child(root)
	var bare := MeshInstance3D.new()
	bare.mesh = BoxMesh.new()
	var ranged := MeshInstance3D.new()
	ranged.mesh = BoxMesh.new()
	ranged.visibility_range_end = 50.0
	var stand_in := MeshInstance3D.new()
	stand_in.mesh = BoxMesh.new()
	stand_in.visibility_range_begin = 50.0
	root.add_child(bare)
	root.add_child(ranged)
	root.add_child(stand_in)
	var owners := ModelLod.audit(root)
	var row: Dictionary = owners.get("model_lod", owners.get("(none)", {}))
	eq(int((row.get("none", [0, 0, 0]) as Array)[1]), 12, "a bare box is 12 triangles without a level of detail")
	eq(int((row.get("range", [0, 0, 0]) as Array)[0]), 1, "one has a distance")
	eq(int((row.get("distant", [0, 0, 0]) as Array)[0]), 1, "one is a distant stand-in")
	eq(ModelLod.bare(root), [36, 12], "a third of the triangles are bare")
	root.free()
