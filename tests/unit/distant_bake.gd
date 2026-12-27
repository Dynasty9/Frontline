extends UnitTest
## A distant mesh made on a worker (DistantMeshes.bake_groups_later, which puts
## the groups' vertices and colours together there) is the mesh made in one
## call on the main thread (_bake_groups): the same vertices in the same colours.


func test_a_tank_baked_on_a_worker_is_the_tank_baked_here() -> void:
	var k := VehicleModels.build("tank", 0, 7, false, false)
	var groups := {}
	Mats.collect(k.root, Transform3D.IDENTITY, groups, [], [], true, true, true)
	k.root.free()
	_same_both_ways(groups, "tank")


func test_a_soldier_baked_on_a_worker_is_the_soldier_baked_here() -> void:
	var model := SoldierModel.new()
	add_child(model)
	model.build("mg_gunner", 1, 11)
	var groups := {}
	Mats.collect(model, Transform3D.IDENTITY, groups, [], [], true, true, true)
	model.queue_free()
	_same_both_ways(groups, "machine gunner")


func _same_both_ways(groups: Dictionary, what: String) -> void:
	check(groups.size() > 1, "a %s has several groups (%d)" % [what, groups.size()])
	DistantMeshes._baked.clear()
	var here := DistantMeshes._bake_groups(groups, true)
	DistantMeshes._baked.clear()
	var job := DistantMeshes.bake_groups_later(groups, true)
	check(job.has("task") or OS.has_feature("web"), "the %s is made on a worker" % what)
	var there := DistantMeshes.bake_result(job)
	DistantMeshes._baked.clear()
	check(here != there, "two meshes were made, not one kept")
	eq(there.get_surface_count(), here.get_surface_count(), "the %s's surfaces" % what)
	var a := here.surface_get_arrays(0)
	var b := there.surface_get_arrays(0)
	var colours: PackedColorArray = a[Mesh.ARRAY_COLOR]
	check(colours.size() > 100, "the %s has its colours (%d)" % [what, colours.size()])
	check(a[Mesh.ARRAY_VERTEX] == b[Mesh.ARRAY_VERTEX], "the %s's vertices are the same both ways" % what)
	check(colours == b[Mesh.ARRAY_COLOR], "the %s's colours are the same both ways" % what)
	check(a[Mesh.ARRAY_INDEX] == b[Mesh.ARRAY_INDEX], "the %s's triangles are the same both ways" % what)
