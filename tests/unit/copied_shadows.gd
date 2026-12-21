extends UnitTest
## Tracks, sandbag walls and the men's shared figures, one shape drawn many
## times over, cast their shadows through a shadows-only twin (ShadowProxies.cast_copies_through_proxy)
## that steps down its levels of detail sooner than what the eye sees.


func _check_twin(mmi: MultiMeshInstance3D, what: String) -> void:
	var twins := mmi.get_children().filter(func(c: Node) -> bool: return c.has_meta(&"shadow_proxy"))
	eq(twins.size(), 1, "%s casts through one twin" % what)
	if twins.size() != 1:
		return
	var twin: MultiMeshInstance3D = twins[0]
	eq(mmi.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts nothing itself" % what)
	eq(ShadowProxies.shadow_of(mmi), GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "%s remembers that it casts" % what)
	eq(twin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "%s: its twin is never seen" % what)
	eq(twin.multimesh, mmi.multimesh, "%s: its twin lies where it does" % what)
	eq(twin.transform, Transform3D.IDENTITY, "%s: its twin stands where it does" % what)
	check(twin.lod_bias < mmi.lod_bias, "%s: its shadow is drawn lighter" % what)
	check(ModelLod.has_levels(twin.multimesh.mesh), "%s has lighter versions for its shadow to use" % what)


func test_each_track_casts_through_a_lighter_twin() -> void:
	for kind: String in ["tank", "old_tank", "ifv"]:
		var model := VehicleModels.build(kind, 0, 3)
		add_child(model.root)
		eq(model.belts.size(), 2, "%s has two tracks" % kind)
		for belt: MultiMeshInstance3D in model.belts:
			_check_twin(belt, "%s's track" % kind)
		model.root.free()


func test_a_sandbag_wall_casts_through_a_lighter_twin() -> void:
	var wall := Structure.preview_model("sandbags", 0)
	add_child(wall)
	var seen := 0
	for mmi: MultiMeshInstance3D in wall.find_children("*", "MultiMeshInstance3D", true, false):
		if not mmi.has_meta(&"shadow_proxy"):
			_check_twin(mmi, "a sandbag wall")
			seen += 1
	check(seen > 0, "the wall is laid of bags")
	wall.free()


func test_the_shared_figures_cast_through_a_lighter_twin() -> void:
	var world := World.new()
	world.has_view = false
	var batch := SoldierViewBatch.new()
	batch.world = world
	add_child(batch)
	batch.set_process(false)
	batch.prepare("rifleman", 0)
	var pose: int = batch._types["rifleman"][0]
	batch._make_pose(pose, "rifleman", 0, 0, 0)
	_check_twin(batch._group_for(pose, Vector2i.ZERO).node, "a group of men")
	# the shape of a hidden man is only drawn over what hides him
	var outline := batch._shape_for(pose, Vector2i.ZERO, 0).node
	eq(outline.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a hidden man's shape casts nothing")
	eq(outline.get_child_count(), 0, "nor has it a twin that would")
	batch.free()
	world.free()
